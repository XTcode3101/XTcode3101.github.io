---
title: "Agent = Model + Harness: Deep Agents Overview"
description: "Agent = Model + Harness: dissecting the 4 pillars of Deep Agents (Execution Environment, Context, Delegation, Steering) and comparing with OpenClaw."
date: 2026-12-01 07:20:00 +0700
categories:
  - AI & Agent
  - LangChain
tags:
  - deep-agents
  - agent-harness
  - langchain
  - context-engineering
  - subagent
  - openclaw
pin: false
toc: true
media_subpath: /assets/img/posts/
---

Hello, fellow tech enthusiasts! Today we're popping the hood on **Deep Agents** — an open-source library built by the **LangChain** team on top of LangGraph. In short, Deep Agents ships a complete "harness" out of the box so you can build agents capable of planning, working with files, delegating to subagents, and running long-horizon tasks without having to reimplement the entire wrapper around the LLM from scratch.

---

## Agent Harness: The Layer That Turns an LLM into an Agent

An LLM, no matter how capable, fundamentally does only one thing: take text in and generate text out. It cannot read files on its own, call APIs on its own, or remember anything once a session ends. So how do you turn that "text-generation engine" into an agent that can complete multi-step tasks autonomously?

The answer lies in the **Agent Harness** — the software layer wrapping around the language model. The harness orchestrates the loop between the model and the outside world: it provides and executes tools, manages context and state, controls execution flow, enforces limits, and records everything the agent does.

The illustration below shows this intuitively: the model sits at the center, while the harness forms the surrounding ring of skills, tools, context, subagents, system prompt, and memory.

![Agent = Model + Harness: model at the center, surrounded by skills, tools, context, subagents, system prompt, and memory](harness-deepagent-image8.png)
*The model is the brain; the harness is the body and senses that let that brain act.*

From there, we can summarize the idea in a crisp formula:

> **Agent = Model + Harness**

In this formula, the two sides have cleanly separated responsibilities:

- **Model** is responsible for reasoning and deciding the next action.
- **Harness** is responsible for providing the environment and mechanisms needed for the model to execute those decisions in a controlled way.

Interestingly, the harness concept **does not have a fixed structure** — each framework or agent system organizes it differently, with building blocks such as context, tool, memory, state, and execution orchestration. For example, LangChain/LangGraph gives you all the "bricks" to build a harness yourself: prompts, messages, tools, memory, checkpointers, and state.

Deep Agents takes it one step further: instead of leaving you to assemble everything by hand, it organizes harness capabilities into **four clear pillars**:

- **Execution Environment** – provides the environment and capabilities for the agent to execute actions.
- **Context** – provides and manages the information the agent needs during reasoning.
- **Delegation** – allows the agent to split tasks and hand off work to other agents or subagents.
- **Steering** – guides, controls, and constrains agent behavior during execution.

These four pillars form the foundation of the Deep Agent Harness, enabling an agent not just to reason, but to act, maintain context, delegate work, and operate under proper safeguards. Let's walk through each pillar one by one.

## Execution Environment: Where the Agent Actually Gets Things Done

An agent that can think but cannot act is no different from a consultant sitting in an ivory tower. The first pillar — **Execution Environment** — gives the agent hands to execute actions, process data, and interact with systems. It consists of three core components:

- **Tools**: the tools the agent uses to perform actions.
- **Backend**: the environment and mechanism where the agent's operations run.
- **Interpreter**: an in-memory workspace allowing the agent to run code and process logic inside the agent loop.

### 1. Tools

Deep Agents lets the agent use user-supplied tools, including **custom tools** and **MCP tools**. Even if you haven't declared any custom tools yet, the agent doesn't start empty-handed: the library comes with a set of **built-in tools** for filesystem operations and task orchestration, depending on the backend and configuration.

The table below lists the default tools installed when creating an agent — from `ls`, `read_file`, `write_file`, `edit_file` to `glob`, `grep`, `execute`, and especially `task` for spawning subagents.

![List of built-in tools in Deep Agents: ls, read_file, write_file, edit_file, delete, glob, grep, execute, task](harness-deepagent-image6.png)
*The default toolkit of a Deep Agent — note that `execute` is only available with sandbox backends.*

Once the agent has tools in hand, the next question is: when it calls `write_file`, where does that file actually get written? That's the job of the Backend.

### 2. Backend

The **Backend** is the layer that provides the execution environment and mechanism for the agent. Deep Agents supports several backend types: filesystem, shell (optional), and sandbox (isolated execution environment).

The backend determines how operations like reading/writing files, searching data, or running Bash commands are carried out. Alongside this, Deep Agents supports **permission** configuration to strictly control which operations the agent is allowed to perform on each backend.

Looking at the table below, you'll see a wide spectrum of options: from the default backend storing files in LangGraph state, to local filesystem persistence, durable cross-thread stores, isolated sandboxes, local shell, and a Composite backend that routes different paths to different backends.

![Backends supported by Deep Agents: Default, Local filesystem, Durable store, Context Hub, Sandbox, Local shell, Composite](harness-deepagent-image1.png)
*Each backend represents a trade-off between persistence, isolation, and flexibility.*

### 3. Interpreter

The final piece of the Execution Environment is the **Interpreter** — an **in-memory** programming workspace living right inside the agent loop. Here, the agent can write and run code to compute, process data, combine multiple tools, hold intermediate state, and — most valuably — control exactly what information gets returned to the model.

At this point you might wonder: if we already have Shell/Sandbox, why do we need an Interpreter? The two serve different purposes:

- **Shell/Sandbox** focuses on letting the agent interact with an **external** execution environment: running commands, installing dependencies, manipulating files.
- **Interpreter** focuses on executing **logic**, coordinating tools, and processing data **right inside the agent loop**.

With the Interpreter, the agent can write code that invokes tools or spawns subagents according to its configuration — paving the way for dynamic workflows we'll revisit in the Delegation section.

## Context: What the Agent Needs to Know, and When

Having hands is great, but how well an agent performs depends largely on what it "sees" in its head. **Context** is the collection of information and instructions provided to the agent during execution, helping it understand the task, grasp the current state, and make the right decisions.

In Deep Agents, context can come from multiple sources, with four key mechanisms:

- **Profiles**: harness configurations tailored to a specific model or provider, allowing customization of system prompts, tool descriptions, tools, middleware, and subagent settings.
- **Skill**: specialized instructions that help the agent perform a specific type of task.
- **Memory**: information stored from previous interactions or sessions and brought into context when needed.
- **Retrieved Context**: information retrieved by the agent during execution via tools, MCP, search, databases, RAG, etc.

Wrapping all of this together is **Context Engineering** — the process of selecting, organizing, and delivering **the right information and tools, in the right format, at the right time** so the agent can complete tasks reliably. Let's see how each mechanism contributes.

### 1. Profiles

Every model has its own "personality": a prompt that works well for one model may not work as well for another. **Profiles** exist to solve exactly that — they are configurations that customize how Deep Agents initializes models and runs the harness for a specific model or provider. There are two main types.

**Harness Profile** customizes harness behavior for a model/provider, including system prompt, tool descriptions, tools, middleware, and general-purpose subagent configuration. The nice part is that these settings are **applied automatically** when the agent uses the matching model/provider, with no changes to agent initialization code. The table below summarizes the configurable fields:

![Harness Profile components: base_system_prompt, system_prompt_suffix, tool_description_overrides, excluded_tools, excluded_middleware, extra_middleware, general_purpose_subagent](harness-deepagent-image7.png)
*Harness Profile lets you fine-tune nearly every layer of the harness per model.*

**Provider Profile**, on the other hand, configures default parameters when initializing the model, such as `temperature`, `timeout`, and pre-init logic. Provider Profile **does not change the harness**; it primarily packages integrations, sets defaults, or computes runtime configuration:

![Provider Profile components: init_kwargs, pre_init, init_kwargs_factory](harness-deepagent-image3.png)
*Provider Profile only touches model initialization, leaving the harness untouched.*

Put simply:

- **Harness Profile** → configures how the agent/harness **behaves**.
- **Provider Profile** → configures how the model is **initialized**.

### 2. Skill

One of the biggest enemies of an agent is **context bloat** — stuffing too many instructions into the context upfront, which dilutes the model's attention and wastes tokens. **Skills** avoid this through on-demand loading: when the agent starts up, it only sees a brief summary of each skill; only when it recognizes that a task needs a particular skill does it read the `SKILL.md` file to load the full instructions into context.

Skills can also be shared across multiple agents/projects, and a single agent can combine multiple skills, each covering a distinct capability. A skill typically includes:

- **Name**: identifier of the skill.
- **Description**: a concise summary of the skill's capability and when the agent should use it. This is the **most important** part for the agent to decide whether to load the skill.
- **Instructions**: detailed steps, workflows, and principles for carrying out the task.
- **Resources**: assets the skill relies on, such as:
  - **Tools**: required tools/APIs/MCP tools.
  - **Files**: data files, templates, or configs.
  - **References**: documentation or knowledge bases.
  - **Scripts**: ready-to-run scripts/code.
- **Examples**: sample inputs/outputs or typical usage scenarios.
- **Constraints / Rules**: limits, conditions, or rules the agent must obey when using the skill.
- **Dependencies**: other skills, tools, packages, or resources the skill depends on.
- **Output format**: specification of the output structure or format.
- **Directory structure**: layout of the folder containing `SKILL.md` and accompanying resources.

A typical skill directory looks like this — `SKILL.md` serves as the "front door", while references, scripts, templates, and assets sit in rooms behind it:

![Directory structure of a skill: SKILL.md, references/, scripts/, templates/, assets/](harness-deepagent-image5.png)
*A cleanly packaged skill, easy to share across agents and projects.*

### 3. Memory

Skills teach the agent "how to do things", while **Memory** helps the agent "remember past events". Memory lets the agent retain and reuse information across interactions or sessions, maintaining knowledge and improving performance on future tasks.

Deep Agents takes a very pragmatic approach: **filesystem-backed memory**, where memory is stored as files. The agent reads, writes, and updates memory using the exact same familiar filesystem tools like `read_file`, `write_file`, `edit_file`, etc. Where and how memory files are stored is determined by the **Backend** the agent uses — showing once again how tightly the harness pillars interlock.

Memory can also be organized and isolated by **user** or by **session/thread**, depending on the backend and storage configuration. For instance, with per-user memory, each user can have their own namespace or memory directory.

### 4. Retrieved Context

The final piece of Context is **Retrieved Context** — information the agent actively pulls from external data sources during execution and injects into context for the LLM to use.

This mechanism helps the agent overcome two inherent limitations of LLMs:

- **Context limits**: fetch only relevant pieces instead of dumping an entire dataset into the context window.
- **Static knowledge**: retrieve fresh data or information outside the model's training data.

Sources of Retrieved Context can be quite diverse:

- **RAG / Vector Database**: retrieve relevant documents or passages.
- **Database**: fetch data via queries.
- **Search**: search the web or internal systems.
- **Tools / MCP**: pull data from external systems, APIs, or services.
- **Files**: read files the agent has permission to access.

## Delegation: When an Agent Knows How to Delegate

No matter how cleverly you manage context, a single agent still has limits. When a task grows large, the most natural solution — just like in a human team — is to split the work. **Delegation** is the agent's ability to decompose a task into subtasks and assign them to subagents. The model acts as the planner, deciding when delegation is needed and picking the right subagent.

Deep Agents supports subagents for specialized work: the main agent uses the `task()` tool to hand off work to a subagent and receive the result back.

One of the primary reasons to use subagents is to fight **Context Bloat**. During execution, an agent may need to call many tools — web search, reading files, querying databases — generating huge amounts of intermediate results that quickly fill the main agent's context window. Subagents **isolate** detailed execution: tool calls and intermediate results stay inside the subagent's own context, while the main agent mainly receives the final output. That keeps the main agent's context clean and focused on high-level coordination.

So when should you use subagents? These scenarios fit best:

- **Multi-step tasks**: tasks with many processing steps that would bloat the main agent's context.
- **Specialized domains**: tasks requiring specialized instructions, tools, or domain knowledge.
- **Different model capabilities**: tasks that benefit from a model with different capabilities or settings than the main agent.
- **High-level coordination**: when you want the main agent focused on planning and orchestration rather than getting bogged down in subtask details.

Even better, Deep Agents lets the agent use **code** to dynamically create and orchestrate workflows or **dynamic subagents** at runtime. Rather than predefining the entire workflow upfront, the agent inspects the actual task requirements to spin up subagents, assign tasks, chain steps, and coordinate them — tailoring the workflow to each task.

The two diagrams below illustrate two classic orchestration patterns. First is **routing**: a classifier reads the task and forwards it to the right specialist agent (bug, feature, or question).

![Routing pattern: Task goes through Classifier and is routed to Agent A, B, or C depending on bug, feature, or question](harness-deepagent-image2.png)
*Routing: each type of work goes to the right "specialist".*

Next is **fan-out / fan-in**: a list of items is distributed across multiple workers running in parallel, then collected and synthesized into a final output.

![Fan-out/fan-in pattern: Items distributed to parallel Workers, then Collect and Synthesize](harness-deepagent-image4.png)
*Fan-out / fan-in: divide and conquer, then bring it all together.*

## Steering: Keeping a Human Hand on the Wheel

An agent that can act on its own, remember things, and delegate work sounds awesome — until you worry about it emailing your boss by mistake or wiping a database. That's why the last pillar, **Steering**, exists.

Steering is the ability for humans to **intervene and adjust** the agent's execution while it is running. Instead of letting the agent run completely unchecked, users retain control over critical actions.

Deep Agents supports **Human-in-the-Loop (HITL)** via LangGraph's interrupt mechanism. With the `interrupt_on` parameter, you can configure exactly which tools require **human approval** before executing.

Steering is especially valuable for operations with side effects or risk: sending emails, deleting data, modifying configurations, or acting on external systems. Beyond approvals, Steering also allows monitoring, adjusting, or stopping agents/subagents mid-flight, ensuring humans stay in control of complex workflows.

## OpenClaw: Putting Deep Agents Side by Side

Now that we understand Deep Agents' four pillars, it's fascinating to compare it with another name getting lots of attention: **OpenClaw** — an open-source personal AI assistant running on the user's own machine. At first glance the two may look similar, but the closer you look, the clearer it becomes that they operate at very different layers.

### Similarities

First, both share plenty of common "DNA":

- **Both follow the Agent = Model + Harness model.** Both run a loop where the model calls tools, receives results, and repeats until done.
- **Both provide tools and an execution environment.** Both support custom tools, MCP, file operations, and shell execution, and both can run in a sandbox (OpenClaw typically uses the `exec` tool for commands).
- **Both use Skills** to load specialized instructions on demand (OpenClaw follows the AgentSkills standard).
- **Both have Memory** so the agent retains information across sessions.
- **Both handle long context**, such as via compaction.
- **Both support subagents** to split work.
- **Both include human oversight** for risky operations: Deep Agents via `interrupt_on`, OpenClaw via exec approval and tool-blocking hooks.

### Differences

Those similarities are only on the surface. The comparison table below highlights how their **nature and scope** diverge:

| Criterion | Deep Agents | OpenClaw |
|---|---|---|
| Nature | Harness for the agent loop; a library for building agents | Gateway (background server) wrapping a harness |
| Scope | Inside the agent loop: execution, context, delegation, steering | Also the outer layer: chat channels, sessions, routing, proactive runs |
| Input | Prompts or calls from application code | Messages from chat apps (Telegram, Slack, WhatsApp, Zalo...), cron schedules, webhooks |
| State | Depends on how the app configures backend and checkpointer | Sessions and transcripts durably stored in the Gateway (SQLite) |
| Execution model | Runs when called by an application | Always-on, capable of self-triggering |
| Agent loop | The harness itself is the loop | Built-in `openclaw` runtime, swappable with other harnesses (Codex, Copilot, Claude CLI) |
| Extensibility | Via middleware, profiles, tools | Via plugin system (channels, providers, memory, harnesses, tools) |
| Steering | Interrupt before running a tool (LangGraph HITL) | Inject messages mid-run (steer, interrupt), approve right in chat, tool-blocking hooks |
| Default security | Depends on backend and permission config | Sandbox and exec approval off by default; requires deliberate hardening |
| Devices | Out of scope | Has nodes (phone, computer) for camera, screen, location |

### Takeaways

Overall, the two systems sit at **different layers** rather than competing head-to-head. Deep Agents answers *"how should an agent reason, execute, and coordinate effectively"*. OpenClaw answers *"how does an agent become an always-on assistant that takes commands over chat and operates safely on the user's machine"*. And because OpenClaw allows swapping its runtime, in principle a Deep Agents-style harness could serve as the layer running underneath OpenClaw's Gateway.

---

## Conclusion

Today's deep dive boils down to a few key takeaways:

- **Agent = Model + Harness**: the model handles reasoning, while the harness handles everything else needed to turn that reasoning into controlled action.
- **Deep Agents structures the harness into 4 pillars** — Execution Environment, Context, Delegation, Steering — making agent development systematic rather than ad-hoc.
- **Fighting context bloat is the common thread**: from on-demand Skills and targeted Retrieved Context to subagents isolating intermediate results.
- **Deep Agents and OpenClaw complement each other**: one optimizes what happens "inside" the agent loop, while the other handles the "outside" — chat channels, sessions, and continuous operation.

If you're planning to build your own agent, start with a simple question: does your harness cover all four pillars? What about you — are you using Deep Agents, OpenClaw, or rolling your own harness? Share your thoughts below to discuss. See you in the next post!

---

## References

- [Deep Agents Overview — LangChain Docs](https://docs.langchain.com/oss/python/deepagents/overview)
- [Hands-on Practice Repo: study-deepagents (GitHub)](https://github.com/XTcode3101/study-deepagents)
