// STORY session hooks for Pi.
//
// Pi's extension point is TypeScript, not a command-hook table, so this file
// plays the part .agents/hooks.json, .claude/settings.json, .codex/hooks.json,
// .cursor/hooks.json, .devin/hooks.v1.json, .dsh/hooks.json, and
// .qwen/settings.json play in the other trees: it is the registration, and the
// three scripts beside this file are the logic, one copy per tree as everywhere
// else. They sit here rather than in .pi/hooks/ because Pi reserves that name for
// the old extensions directory and warns whenever it exists. Pi discovers
// .pi/extensions/*/index.ts by itself once the project is trusted, so there is
// nothing to register by hand and nothing to merge after an update.
//
// What it wires:
//   - model-id provenance and the project-memory index, injected as one message
//     before the first agent run, and again whenever the model changes
//   - the commit guard, on the bash tool, declining what the STORY git safety
//     policy forbids
//
// What it deliberately does not wire: the involve gate. That hook exists to
// answer the permission prompt before a file edit while .env reads INVOLVE=low,
// and Pi ships no permission prompts — there is no prompt to skip, so the level
// governs only what the skills themselves ask.

import { CONFIG_DIR_NAME, isToolCallEventType, type ExtensionAPI } from "@earendil-works/pi-coding-agent";
import { join } from "node:path";

export default function (pi: ExtensionAPI) {
    // The context message is injected at a prompt rather than at session start,
    // because session_start cannot add to the conversation. Pending is set again
    // on a model change so the provenance line that reaches the writing turn is
    // the model actually writing.
    let pending = true;
    let injectedModel = "";

    const hook = (cwd: string, name: string) => join(cwd, CONFIG_DIR_NAME, "extensions", "story-hooks", name);

    const run = async (script: string, args: string[], timeoutMs = 10000) => {
        try {
            const result = await pi.exec("bash", [script, ...args], { timeout: timeoutMs });
            const killed = Boolean((result as { killed?: boolean }).killed);
            return {
                code: result.code,
                text: result.stdout.trim(),
                stderr: (result.stderr ?? "").trim(),
                killed,
            };
        } catch (err) {
            const message = err instanceof Error ? err.message : String(err);
            return { code: -1, text: "", stderr: message, killed: false };
        }
    };

    // The two context hooks say what they have to say on stdout and exit 0.
    const context = async (cwd: string, name: string, args: string[] = []) => {
        const { code, text, killed } = await run(hook(cwd, name), args, 10000);
        return code === 0 && !killed ? text : "";
    };

    pi.on("session_start", async () => {
        pending = true;
        injectedModel = "";
    });

    pi.on("model_select", async (event) => {
        if (modelId(event.model) !== injectedModel) pending = true;
    });

    pi.on("before_agent_start", async (_event, ctx) => {
        if (!pending && modelId(ctx.model) === injectedModel) return;
        pending = false;
        injectedModel = modelId(ctx.model);

        const parts = [
            await context(ctx.cwd, "story_model_id.sh", [injectedModel]),
            await context(ctx.cwd, "story_memory.sh"),
        ].filter((part) => part.length > 0);
        if (parts.length === 0) return;

        return {
            message: {
                customType: "story-context",
                content: parts.join("\n\n"),
                display: false,
            },
        };
    });

    pi.on("tool_call", async (event, ctx) => {
        if (!isToolCallEventType("bash", event)) return;
        // Pass ctx.cwd so worktree and subdirectory commits are evaluated in
        // the right checkout. Fail closed on timeout or execution error because
        // Pi ships no permission prompt to fall back to.
        const { code, text, stderr, killed } = await run(
            hook(ctx.cwd, "story_commit_guard.sh"),
            [event.input.command, ctx.cwd],
            30000,
        );
        if (code === 0 && !killed) return;
        if (text) return { block: true, reason: text };
        const detail = killed ? "timed out after 30s" : (stderr || `exit code ${code}`);
        return {
            block: true,
            reason: `STORY git safety: commit guard failed to complete (${detail}) — refusing to fail open; hand this command to the user to run or fix .pi/extensions/story-hooks/story_commit_guard.sh.`,
        };
    });
}

// ctx.model is the model object, and the id alone is what the provenance rule
// records. The provider goes with it because two providers serve the same id
// under different names, and an artifact says which one wrote it.
function modelId(model: { id?: string; provider?: string } | undefined): string {
    if (!model?.id) return "";
    return model.provider ? `${model.provider}/${model.id}` : model.id;
}
