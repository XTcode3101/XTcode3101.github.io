---
title: "Pi Coding Agent: The 3-Layer Architecture of a Minimalist Coding Assistant"
description: "Dissecting Earendil Works' Pi Coding Agent through its 3 layers, Pi AI, Pi Agent Core and Pi Coding Agent: the Agent Loop, hooks, built-in tools and compaction."
date: 2026-12-05 09:00:00 +0700
categories:
  - AI & Agent
  - Coding Agent
tags:
  - pi-coding-agent
  - agent-harness
  - agent-loop
  - compaction
  - mcp
pin: false
toc: true
media_subpath: /assets/img/posts/
---

Hello, fellow tech enthusiasts! Today I want to introduce an interesting name in the world of AI agents for developers: **Pi Coding Agent**, built by **Earendil Works**. Pi is a minimalist yet highly extensible agent harness. You hand it a goal and a working directory, and the agent handles the "hands-on" work: reading code, editing code, running commands. Let's open it up and see which pieces it is made of.

---

### Overview

Pi's core philosophy is refreshingly simple: **adapt to the developer's existing workflow, rather than forcing the developer to change their habits to fit the tool.**

Given a goal and a workspace, Pi can:

- Inspect the directory structure and read file contents.
- Edit and refactor source code.
- Run commands directly in the terminal/operating system.
- Solve complex multi-step programming tasks on its own.

The overall picture of the system is shown below.

![Pi Coding Agent overview](pi-overview.png)
*Pi Coding Agent at a glance: from the user's goal to actions on the workspace.*

To use Pi well, you need to understand the 3 libraries that make up the layered architecture of the whole system:

- **Pi AI**: an abstraction layer over large language models (LLMs), normalizing connections to more than 30 popular AI providers.
- **Pi Agent Core**: provides a standalone Agent Loop, state management (`AgentState`) and orchestration of the execution lifecycle.
- **Pi Coding Agent**: packages the power of the two lower layers into a specialized coding assistant with a ready-made environment for working with software projects.

We'll go from the bottom layer up, starting with where every conversation with the model takes place.

### Pi AI

`@earendil-works/pi-ai` provides one common API for applications to call models from many providers. Responses are streamed incrementally and contain text, reasoning (if the provider supplies it) and tool-call events. Details are in the [Pi AI README v1.0.0](https://github.com/earendil-works/pi/blob/v1.0.0/packages/ai/README.md).

#### Core data types

To talk to many different models in one "common language", we first need a few foundational data types:

| Type | Meaning |
| --- | --- |
| `Model` | `id` and `name` identify the model. `provider`, `api` and `baseUrl` determine how to connect. `input` says whether the model accepts text or images. `contextWindow` is the context capacity, `maxTokens` is the output token limit, `reasoning` indicates reasoning ability and `cost` describes per-token pricing. ([Source](https://github.com/earendil-works/pi/blob/v1.0.0/packages/ai/src/types.ts#L1042-L1072)) |
| `Context` | The data for a single model call. `messages` is the input history. `systemPrompt` and `tools` are optional. Pi puts these two fields into the first `SystemMessage` when it normalizes the context before calling the provider. ([Source](https://github.com/earendil-works/pi/blob/v1.0.0/packages/ai/src/types.ts#L682-L698)) |
| `Tool` | A tool declaration for the model. `name` is the name, `description` describes what it does, `parameters` describes the input structure. For example, TypeBox can declare that the `path` of the `read` tool is a string. ([Source](https://github.com/earendil-works/pi/blob/v1.0.0/packages/ai/src/types.ts#L672-L677) · [Defining tools](https://github.com/earendil-works/pi/blob/v1.0.0/packages/ai/README.md#defining-tools)) |
| `ToolCall` | A concrete call inside `AssistantMessage.content`. `id` is used to match it with the result, `name` selects the tool, and `arguments` holds the actual values, such as `{ "path": "README.md" }`. Agent Core validates `arguments` against `parameters` after receiving the call and before executing the tool. ([ToolCall type](https://github.com/earendil-works/pi/blob/v1.0.0/packages/ai/src/types.ts#L394-L401) · [Argument validation](https://github.com/earendil-works/pi/blob/v1.0.0/packages/agent/src/agent-loop.ts#L667-L681)) |

With the "vocabulary" in place, let's look at the "lines" of a conversation.

#### Message types

| Type | Role | Example |
| --- | --- | --- |
| `SystemMessage` | `system` carries system instructions and tool declarations. | "Answer concisely", along with the `read` tool declaration. |
| `UserMessage` | `user` carries the user's input. | "Read the README and summarize it". |
| `AssistantMessage` | `assistant` carries the model's response as blocks such as text, reasoning or `toolCall`. | The model requests `read` with `path: "README.md"`. |
| `ToolResultMessage` | `toolResult` carries the result of running a tool. `toolCallId` matches `ToolCall.id`, and `isError` says whether the tool failed. | The README content is put into the context so the model can write the summary. |

Full definitions are in the [Message types in Pi AI v1.0.0](https://github.com/earendil-works/pi/blob/v1.0.0/packages/ai/src/types.ts#L474-L575).

But knowing how to call a model is not enough. Who remembers the history, who runs the tools, and who decides when to stop? That is the job of the next layer.

### Pi Agent Core

`@earendil-works/pi-agent-core` is the orchestration core that coordinates the work between model calls. It keeps the conversation history, uses Pi AI's stream function to call the model, and runs the tools supplied by the application. If the model asks to read `README.md`, Agent Core runs the file-reading tool and feeds the result into the next call. See also the [Agent Core README](https://github.com/earendil-works/pi/blob/v1.0.0/packages/agent/README.md#quick-start).

#### 1. Agent state

`agent.state` tells the application what the Agent is **using** (model, tools, `messages` history) and what it is **doing** (`isStreaming`, the message being received and the `pendingToolCalls` set). The application can use `agent.subscribe()` to update the UI whenever the state changes in response to events ([event-driven state updates](https://github.com/earendil-works/pi/blob/v1.0.0/packages/agent/src/agent.ts#L519-L579)).

Now that we know the state, let's get to the heart of the system: the loop.

#### 2. The Agent Loop: Run and Turn

A **Run** is one execution of the Agent. Each **Turn** within a Run consists of one model call plus the handling of any tool calls in that response. Relevant source: [starting the loop](https://github.com/earendil-works/pi/blob/v1.0.0/packages/agent/src/agent-loop.ts#L95-L118) and [handling tools and closing the Turn](https://github.com/earendil-works/pi/blob/v1.0.0/packages/agent/src/agent-loop.ts#L224-L271).

The diagram below traces the whole event sequence of a Run, from opening to finishing.

![The Pi Agent Loop](pi-agent-loop.png)
*The Agent Loop: a Run contains multiple Turns, each Turn being a model call plus tool handling.*

Following the diagram, there are 4 steps:

1. **Open the Run.** `agent.prompt()` starts the run. The loop emits `agent_start`, then `turn_start` for the first Turn ([start](https://github.com/earendil-works/pi/blob/v1.0.0/packages/agent/src/agent-loop.ts#L95-L118)).
2. **Call the model.** The Agent sends the context and receives the response as a stream. `message_end` finalizes the complete response for that turn ([response streaming](https://github.com/earendil-works/pi/blob/v1.0.0/packages/agent/src/agent-loop.ts#L355-L436)).
3. **Handle tools and close the Turn.** If the model calls `read`, the Agent adds the execution result to the context as a `toolResult`. After handling that turn's calls, the Agent emits `turn_end`. If the model answers directly, the Turn can end without running any tool ([running tools and closing the Turn](https://github.com/earendil-works/pi/blob/v1.0.0/packages/agent/src/agent-loop.ts#L240-L271)).
4. **Loop or finish.** The Agent may open a new Turn so the model can read the `toolResult` and write a summary. When the loop stops, the Agent emits `agent_end`, then goes idle after the listeners for that event have finished ([loop and stop conditions](https://github.com/earendil-works/pi/blob/v1.0.0/packages/agent/src/agent-loop.ts#L260-L298) · [Run state cleanup](https://github.com/earendil-works/pi/blob/v1.0.0/packages/agent/src/agent.ts#L519-L533)).

The loop runs smoothly, but how do we "plug in" tools and "guard the gate" for them? That is where `AgentTool` and hooks come in.

#### 3. AgentTool and hooks

**`AgentTool`** combines the declaration for the model (`name`, `description`, `parameters`) with the executable code (`execute`). For example, the model sees that the `read` tool takes a string `path`. When the model returns a call with `{ "path": "README.md" }`, the Agent validates the arguments and only then calls `execute`, if the call is allowed. `label` is the display name. If the configuration or a tool sets `sequential` mode, the whole group of tool calls in a Turn runs one after another ([README](https://github.com/earendil-works/pi/blob/v1.0.0/packages/agent/README.md) · [choosing the tool execution mode](https://github.com/earendil-works/pi/blob/v1.0.0/packages/agent/src/agent-loop.ts#L473-L488) · [argument validation](https://github.com/earendil-works/pi/blob/v1.0.0/packages/agent/src/agent-loop.ts#L662-L718)).

A **hook** is a callback that lets the application intervene at a step of the Agent Loop:

- `beforeToolCall` receives the call and the validated arguments. It can block the operation, for example refusing to read a file outside the workspace.
- `afterToolCall` additionally receives the result and the `isError` flag. It can replace the content before the Agent creates the `toolResult`.
- Both receive the loop's `AgentContext` and may receive an `AbortSignal`.

See the [hook types and signatures](https://github.com/earendil-works/pi/blob/v1.0.0/packages/agent/src/types.ts#L98-L123) and the [tool hooks contract](https://github.com/earendil-works/pi/blob/v1.0.0/packages/agent/src/types.ts#L294-L315).

There is one more practical situation: the agent is busy working and you want to chime in. What then?

#### 4. Message queues

Pi handles this with two queues:

- `steer()` queues an instruction for the next Turn, after the Agent finishes handling the current Turn's tool calls.
- `followUp()` queues a message to be handled when the Turn loop runs out of work. That message can open additional Turns within the same Run.
- `steeringMode` and `followUpMode` configure each queue separately. `"one-at-a-time"` (the default) takes one message at a time. `"all"` takes every waiting message in one go and puts them into the context as separate messages.

See also: [queues and dequeue modes](https://github.com/earendil-works/pi/blob/v1.0.0/packages/agent/README.md) · [how the loop processes queues](https://github.com/earendil-works/pi/blob/v1.0.0/packages/agent/src/agent-loop.ts#L190-L201) · [Turn transition conditions](https://github.com/earendil-works/pi/blob/v1.0.0/packages/agent/src/agent-loop.ts#L269-L298).

At this point we have a "brain" that can call models and run tools. What remains is attaching it to a real software project. That is the role of the top layer.

### Pi Coding Agent

`@earendil-works/pi-coding-agent` is the application layer that works with the project directory. The CLI or SDK creates an `AgentSession` that connects history, resources, model and tools to the Pi Agent Core loop ([CLI and SDK](https://github.com/earendil-works/pi/blob/v1.0.0/packages/coding-agent/docs/cli-integration.md) · [session creation](https://github.com/earendil-works/pi/blob/v1.0.0/packages/coding-agent/src/core/sdk.ts#L167-L184)).

The figure below shows how the modules in this layer connect to each other.

![Pi Coding Agent architecture](pi-coding-agent-architecture.png)
*Pi Coding Agent architecture: the modules revolve around `AgentSession`.*

#### 1. Main modules

| Module | Role in a working session |
| --- | --- |
| **CLI and SDK** | The CLI receives commands and picks the interactive, print, JSON or RPC mode. A TypeScript application can use the SDK and call `createAgentSession()` directly. The entry points share the same session management. ([CLI Integration](https://github.com/earendil-works/pi/blob/v1.0.0/packages/coding-agent/docs/cli-integration.md) · [SDK](https://github.com/earendil-works/pi/blob/v1.0.0/packages/coding-agent/docs/sdk.md)) |
| **`AgentSession`** | The hub of a conversation. It receives prompts, applies resources, connects the model and tools to Agent Core, then forwards events back to the CLI or application. For example, a UI can display each chunk of the response when the user asks to "read the README and summarize it". ([Session lifecycle and SDK events](https://github.com/earendil-works/pi/blob/v1.0.0/packages/coding-agent/docs/sdk.md#session-lifecycle)) |
| **`SettingsManager` and `ResourceLoader`** | Settings provide per-user and per-project configuration. The resource loader finds instruction files, skills, prompt templates, themes and extensions. Instruction files such as `AGENTS.md` are placed into the context as guidance. For skills, the system prompt contains the name, description and path of the available skills. When a task needs a specific skill, the model reads `SKILL.md` for the detailed instructions, or the user picks it directly with `/skill:name`. ([Configuration and instruction files](https://github.com/earendil-works/pi/blob/v1.0.0/packages/coding-agent/docs/configuration.md) · [How skills load](https://github.com/earendil-works/pi/blob/v1.0.0/packages/coding-agent/docs/skills.md#understand-how-skills-load)) |
| **`SessionManager`** | Manages the session history tree, usually stored as JSONL. When reopening or switching branches, it rebuilds the model's context from the selected branch and the relevant compaction summaries. Other branches stay in the session history. ([Saving and restoring sessions](https://github.com/earendil-works/pi/blob/v1.0.0/packages/coding-agent/docs/sdk.md#session-storage)) |
| **`ModelRuntime`** | Manages the available models and credentials. The SDK picks a model for the session, then routes each call through `modelRuntime.streamSimple()`. Pi AI handles the provider communication and normalizes the response. ([Initialization and model selection](https://github.com/earendil-works/pi/blob/v1.0.0/packages/coding-agent/src/core/sdk.ts#L167-L222) · [Wiring Agent to ModelRuntime](https://github.com/earendil-works/pi/blob/v1.0.0/packages/coding-agent/src/core/sdk.ts#L367-L387)) |
| **Tools, extensions and MCP** | Coding Agent provides tools for working with the workspace. Extensions can register tools and handle events such as `tool_call` and `tool_result`. MCP connects servers and exposes their tools to the session in the configured visibility mode. Agent Core executes the model's calls through the loop. ([Extensions](https://github.com/earendil-works/pi/blob/v1.0.0/packages/coding-agent/docs/extensions.md) · [MCP tool exposure](https://github.com/earendil-works/pi/blob/v1.0.0/packages/coding-agent/docs/mcp.md#control-tool-exposure) · [Agent Loop](https://github.com/earendil-works/pi/blob/v1.0.0/packages/agent/src/agent-loop.ts#L240-L271)) |

In short, the main flow is **CLI or SDK → AgentSession → Agent Core → Pi AI**. When the model calls `read`, Agent Core uses the tool supplied by Coding Agent and puts the result into the next Turn ([wiring session and Agent](https://github.com/earendil-works/pi/blob/v1.0.0/packages/coding-agent/src/core/sdk.ts#L367-L438) · [tool call flow](https://github.com/earendil-works/pi/blob/v1.0.0/packages/agent/src/agent-loop.ts#L240-L271)).

Speaking of tools, let's see which "instruments" Pi ships with.

#### 2. Built-in tools

| Group | Tools |
| --- | --- |
| Enabled by default | `read`, `bash`, `edit`, `write` |
| Can be enabled | `grep`, `find`, `ls`, `powershell` |
| Provided by the application or integrations | Tools from extensions, MCP servers or the SDK `customTools` option |

##### `read` · Read files

- Reads text and images. The tool can resize images and warns when the model does not support image input.
- Reads in parts with `offset` (1-based) and `limit`. When the result is truncated, the message gives the `offset` to continue from, for example `Use offset=501 to continue`.
- `ReadOperations` is the point for replacing the I/O layer, for example when integrating a remote file source. A renderer formats the result for display in the UI.

##### `write` · Create or overwrite files

- Creates a new file or replaces the entire content of a file. The tool creates any missing parent directories.
- `withFileMutationQueue` coordinates edits to the same file to reduce conflicts when tools run concurrently.
- `throwIfAborted()` checks the abort signal around I/O operations.

##### `edit` · Edit piece by piece

- Replaces `oldText` with `newText`. Use `edits[]` to change multiple locations in one call.
- `prepareEditArguments` prepares the input. The tool handles the BOM and preserves the file's line endings (`\r\n` or `\n`).
- The result includes a diff and a unified patch so you can see the changed lines.

##### `bash` · Run shell commands

- Runs commands in a child process and streams output to the UI as it arrives.
- When output is truncated, it keeps the tail and saves the full output to a temp file `pi-bash-*.log`.
- On timeout or cancellation, the tool uses `killProcessTree` to stop the whole process tree.
- Provides session environment variables, such as `PI_SESSION_ID` and `PI_MODEL`.

##### Supporting tools

Use `grep` to search file contents, `find` to search by path, `ls` to list directories and `powershell` to run PowerShell commands.

With the tools in place, the next question is where Coding Agent plugs in the hooks of Agent Core.

#### 3. Where does Coding Agent use hooks?

- **Before calling the model**: the SDK converts messages with `convertToLlm` and connects `streamFn` to `ModelRuntime`. `AgentSession` can adjust the context and choose the model for the request through `prepareRequest` ([SDK model and stream wiring](https://github.com/earendil-works/pi/blob/v1.0.0/packages/coding-agent/src/core/sdk.ts#L253-L387) · [request preparation](https://github.com/earendil-works/pi/blob/v1.0.0/packages/coding-agent/src/core/agent-session.ts#L716-L792)).
- **When running tools**: `beforeToolCall` lets you apply rules to validate calls, while `afterToolCall` lets you modify the result before it enters the conversation ([tool hooks contract](https://github.com/earendil-works/pi/blob/v1.0.0/packages/agent/src/types.ts#L294-L315) · [extension events](https://github.com/earendil-works/pi/blob/v1.0.0/packages/coding-agent/docs/extensions.md)).
- **Between Turns**: `finishTurn` handles the end of a turn. `prepareNextTurn` can prepare the context again, for instance by running compaction before the next turn. `agent.subscribe()` is the channel for receiving events to track session progress ([Turn boundary](https://github.com/earendil-works/pi/blob/v1.0.0/packages/agent/src/agent-loop.ts#L169-L201) · [compaction](https://github.com/earendil-works/pi/blob/v1.0.0/packages/coding-agent/docs/compaction.md) · [SDK events](https://github.com/earendil-works/pi/blob/v1.0.0/packages/coding-agent/docs/sdk.md#subscribing-to-events)).

Speaking of compaction, this is the lifesaver for long working sessions.

#### 4. Compaction

The longer the conversation, the more the context grows, and sooner or later it hits the ceiling. **Compaction** is the mechanism that lets the Agent keep working in that situation. Instead of keeping all the old content in the context, the system creates a structured summary that retains the goal, progress, decisions and information needed for the next steps. This way, the AI model on the next turn can pick up the unfinished work.

The summary must include:

- **Goal**: the user's objective.
- **Constraints & Preferences**: constraints and preferences.
- **Progress**: what is done, in progress and blocked.
- **Key Decisions**: important decisions and their reasons.
- **Next Steps**: the next steps, in order.
- **Critical Context**: essential information that must be kept.

Accompanying requirements: keep the content concise, follow the format exactly, and preserve file paths, function names and error messages.

As for the trigger: when the context exceeds the maximum, the system calls a sub-model to summarize and return exactly the fields above.

### Hands-on with Pi

The best way to remember an architecture is to run it yourself. I've gathered the hands-on material, a detailed report, a curated list of resources and the diagrams (`.drawio` files) of the Agent Loop and the Coding Agent architecture into a public repo: [XTcode3101/study-pi-earendil](https://github.com/XTcode3101/study-pi-earendil).

A suggested hands-on path:

1. Use the package table in the [root README](https://github.com/earendil-works/pi/blob/v1.0.0/README.md) to pick the right layer: just calling LLMs (`pi-ai`), building your own agent with tools (`pi-agent-core`), or using a ready-made coding session (`pi-coding-agent`).
2. Open [`agent-loop.ts`](https://github.com/earendil-works/pi/blob/v1.0.0/packages/agent/src/agent-loop.ts) and trace the request "read the README and summarize it": note the two model calls and the file-read result sitting between them.
3. Follow the [SDK example](https://github.com/earendil-works/pi/blob/v1.0.0/packages/coding-agent/docs/sdk.md): create a session with `createAgentSession()`, send a question with `session.prompt()`, get the text via `getLastAssistantText()` and call `dispose()` in a `finally` block. Then compare the events you receive with the final text.

### References

- [Pi Coding Agent SDK](https://github.com/earendil-works/pi/blob/v1.0.0/packages/coding-agent/docs/sdk.md) (v1.0.0): `AgentSession` lifecycle, session storage.
- [earendil-works/pi repo at tag v1.0.0](https://github.com/earendil-works/pi/tree/v1.0.0) and the READMEs: [pi-coding-agent](https://github.com/earendil-works/pi/blob/v1.0.0/packages/coding-agent/README.md), [pi-agent-core](https://github.com/earendil-works/pi/blob/v1.0.0/packages/agent/README.md), [pi-ai](https://github.com/earendil-works/pi/blob/v1.0.0/packages/ai/README.md).
- Topic docs: [Extensions](https://github.com/earendil-works/pi/blob/v1.0.0/packages/coding-agent/docs/extensions.md), [MCP](https://github.com/earendil-works/pi/blob/v1.0.0/packages/coding-agent/docs/mcp.md), [Skills](https://github.com/earendil-works/pi/blob/v1.0.0/packages/coding-agent/docs/skills.md), [Compaction](https://github.com/earendil-works/pi/blob/v1.0.0/packages/coding-agent/docs/compaction.md), [Configuration](https://github.com/earendil-works/pi/blob/v1.0.0/packages/coding-agent/docs/configuration.md).
- [Pi has a new home at Earendil](https://pi.dev/changelog/2026/5/7/pi-has-a-new-home): announcement of the repo move and the package scope rename to `@earendil-works`.
- [Pi 1.0](https://earendil.com/posts/pi-1-0/): Earendil's 1.0 release announcement.

---

### Conclusion

Looking back, Pi Coding Agent is built from three clean layers:

- **Pi AI** gathers more than 30 providers into one unified streaming API.
- **Pi Agent Core** handles the Run/Turn loop, state, hooks and the `steer()`/`followUp()` queues.
- **Pi Coding Agent** connects everything to a real project through `AgentSession`, the `read`/`write`/`edit`/`bash` toolset, skills, extensions, MCP and compaction.

Thanks to the layered structure and the hook system, Pi is easy to customize to your own habits, just like its founding philosophy. If you like a small, transparent agent that is easy to take apart and build your own tools on, Pi is well worth a try.

And you? Do you prefer a fully featured agent from day one, or a minimalist harness you assemble yourself? Share your thoughts in the comments. See you in the next post!
