import assert from "node:assert/strict";
import { test } from "node:test";
import { apply, inject, name } from "../../../.dsh/commands/story/lib/index.js";

function setupRouter() {
	const registered = new Map();
	const ctx = {
		commands: {
			register(cmd) {
				registered.set(cmd.name, cmd);
			},
		},
	};
	apply(ctx);
	return registered;
}

function invoke(cmd, rawInput) {
	const followups = [];
	const agent = {
		followup(msg) {
			followups.push(msg);
		},
	};
	const result = cmd.handler({ agent, rawInput });
	return { result, followups };
}

test("DSH story command plugin exports expected Cordis metadata and registers /story and /story-auto", () => {
	assert.equal(name, "story");
	assert.deepEqual(inject, ["commands"]);
	const registered = setupRouter();
	assert.deepEqual([...registered.keys()].sort(), ["story", "story-auto"]);
	for (const cmd of registered.values()) {
		assert.equal(cmd.recordInput, false);
		assert.equal(typeof cmd.description, "string");
		assert.ok(cmd.description.length > 0);
		assert.equal(typeof cmd.input?.hint, "string");
		assert.equal(typeof cmd.handler, "function");
	}
});

test("/story with empty, undefined, or whitespace input routes to story-flow-status with DSH adaptation", () => {
	const registered = setupRouter();
	const story = registered.get("story");
	for (const rawInput of [undefined, "", "   \t\n  "]) {
		const { result, followups } = invoke(story, rawInput);
		assert.deepEqual(result, { kind: "success" });
		assert.equal(followups.length, 1);
		const msg = followups[0];
		assert.match(msg.id, /^[0-9a-f-]{36}$/i);
		assert.equal(msg.role, "user");
		assert.deepEqual(msg.source, { kind: "user" });
		assert.equal(msg.content.length, 1);
		assert.equal(msg.content[0].type, "text");
		const text = msg.content[0].text;
		assert.match(text, /Read `\.agents\/commands\/story\.md`/);
		assert.match(text, /empty request \(select `story-flow-status`\)/);
		assert.match(text, /\/skill:story-<name> <argument>/);
		assert.match(text, /\.dsh\/skills\//);
	}
});

test("/story with non-empty input trims outer whitespace and forwards request verbatim", () => {
	const registered = setupRouter();
	const story = registered.get("story");
	const { result, followups } = invoke(story, "  draft chapter 3 — 检查引用  ");
	assert.deepEqual(result, { kind: "success" });
	assert.equal(followups.length, 1);
	const text = followups[0].content[0].text;
	assert.match(text, /Read `\.agents\/commands\/story\.md` and apply its router to this request: draft chapter 3 — 检查引用/);
	assert.match(text, /\/skill:story-<name> <argument>/);
	assert.match(text, /\.dsh\/skills\//);
});

test("/story-auto with empty, undefined, or whitespace input asks for a goal and carries explicit-grant † subagent rule", () => {
	const registered = setupRouter();
	const storyAuto = registered.get("story-auto");
	for (const rawInput of [undefined, "", "  \n\t "]) {
		const { result, followups } = invoke(storyAuto, rawInput);
		assert.deepEqual(result, { kind: "success" });
		assert.equal(followups.length, 1);
		const text = followups[0].content[0].text;
		assert.match(text, /Read `\.agents\/commands\/story-auto\.md`/);
		assert.match(text, /carries no goal, so ask for one/);
		assert.match(text, /marked †.*explicit grant/);
		assert.match(text, /dispatch one subagent/);
		assert.match(text, /what matched -> what ran -> what it wrote/);
		assert.doesNotMatch(text, /marked † is never started/);
		assert.match(text, /\/skill:story-<name> <argument>/);
		assert.match(text, /\.dsh\/skills\//);
	}
});

test("/story-auto with non-empty input forwards trimmed invocation and generates distinct UUIDs", () => {
	const registered = setupRouter();
	const storyAuto = registered.get("story-auto");
	const first = invoke(storyAuto, "  finish chapter 3 involve=low  ");
	const second = invoke(storyAuto, "finish chapter 3 involve=low");
	assert.deepEqual(first.result, { kind: "success" });
	assert.deepEqual(second.result, { kind: "success" });
	assert.notEqual(first.followups[0].id, second.followups[0].id);
	const text = first.followups[0].content[0].text;
	assert.match(text, /Read `\.agents\/commands\/story-auto\.md` and follow it with this invocation: finish chapter 3 involve=low/);
	assert.match(text, /marked †.*explicit grant/);
	assert.match(text, /dispatch one subagent/);
	assert.doesNotMatch(text, /marked † is never started/);
});
