---
title: "LangChain & LangGraph Overview"
description: "A tour of the core concepts of LangChain (Agent, Models, Messages, Tools, Memory, Streaming, Structured Output, HITL) and LangGraph (State, Nodes & Edges, Checkpoint, Store, Interrupt), plus 5 steps to build a workflow."
date: 2026-11-29 15:00:00 +0700
categories: [AI & Agent, LangChain]
tags: [langchain, langgraph, ai-agent, llm, workflow, human-in-the-loop]
pin: false
toc: true
media_subpath: /assets/img/posts/
---

Hello, fellow tech enthusiasts! Today we're taking a tour of two names that have become almost indispensable for building AI applications: **LangChain**, the open-source framework started by Harrison Chase and launched in October 2022, and **LangGraph**, the library built by the LangChain team itself and announced in early 2024. If LangChain lets you assemble models, tools and data into an agent in just a few lines of code, LangGraph gives you the power to orchestrate multi-step, stateful workflows that can pause and resume reliably.

---

## I. LangChain — The Toolkit for Assembling an Agent

### I.1. What Is an Agent, and What Surrounds It?

Let's start with the concept of an **Agent**. Unlike a chatbot that takes a question and answers once, an agent is a system in which the model can **decide its own actions**, call tools, and repeat the cycle of **reasoning → acting → observing the result** until the task is done or a stop condition is reached.

The diagram below captures exactly that loop: a request goes into the model, the model decides to take an *action* by calling tools, the *observation* is fed back to the model — and the loop only ends when the model is confident enough to produce a *result*.

![Agent loop: request → model → action → tools → observation → model → result](langchain-agent-loop.png)
*The core loop of an agent: the model doesn't answer right away — it "thinks, acts, observes" until it has a result.*

But a model on its own isn't an agent yet. What turns a model into a real working system is the **Agent Harness** — all the mechanisms and components surrounding the agent loop that support and control how the agent operates: prompt/instructions, tools, tool execution, state/context, memory, middleware, checkpoints, permissions, retries, logging and termination conditions.

The next illustration sums this idea up in a memorable formula: **agent = model + harness**, with the model at the center and components such as skills, tools, context, subagents, system prompt and memory orbiting around it.

![Agent = model + harness: skills, tools, context, subagents, system prompt, memory](langchain-agent-harness.png)
*The model is the brain; the harness is the "body" that lets that brain act safely and effectively.*

And that is exactly where **LangChain** comes in. LangChain is an open-source framework for building applications and systems powered by large language models (LLMs). It provides components and abstractions for combining models, tools, data and processing logic into agents — so you don't have to build the whole harness from scratch.

### I.2. Models — The Decision-Making Brain

We said agents have a brain — so how is that brain plugged in? The **Model** is the component responsible for reasoning and decision-making within an agent. It takes in goals, instructions and context, then decides the next step: call a tool, interpret a tool's result, or give the final answer.

The nice thing about LangChain is that you aren't locked into any single provider. Some popular models it supports:

| Provider | Models |
|---|---|
| OpenAI | GPT-5, GPT-4.1, GPT-4o |
| Anthropic | Claude Opus, Claude Sonnet, Claude Haiku |
| Google | Gemini |
| Meta | Llama |
| Mistral AI | Mistral, Mixtral |
| DeepSeek | DeepSeek |
| Qwen (Alibaba) | Qwen |

Whichever model you choose, you'll meet a familiar set of parameters for tuning its "personality" and resilience:

| Parameter | Meaning |
|---|---|
| `model` | Name or identifier of the model and its provider. |
| `api_key` | API key used to authenticate and access the model. |
| `temperature` | Controls the randomness/diversity of the output. Higher values produce more varied output; lower values produce more stable, less random output. |
| `max_tokens` | Maximum number of tokens generated in the output. |
| `timeout` | Maximum time to wait for the model to respond before the request is considered timed out. |
| `max_retries` | Maximum number of automatic retries when a retryable error occurs. |

Put playfully, `temperature` decides whether the model is "creative" or "serious", while `timeout` and `max_retries` are your safety net when the network is flaky or the provider is overloaded.

### I.3. Messages — A Common Language Between App and Model

Now that we have a brain, how do we "talk" to it? The answer is the **Message** — the basic unit for representing and carrying context between an application and a model in LangChain. Each message holds content plus the metadata needed to describe the state of a conversation.

Dissecting a message, we find three parts:

- **Role:** the role of the message, such as `system`, `user`, `assistant` or `tool`.
- **Content:** the actual content — text, images, audio, documents or other data types, depending on the model's capabilities.
- **Metadata:** additional information such as message ID, response details, token usage, and so on.

The catch is that every provider has its own format. LangChain solves this neatly with a **unified message standard**, so an application can switch between models without rewriting how messages are represented for each provider.

That standard defines four basic message types, matching the four "roles" in a conversation:

- **System message:** sets the rules — defines how the model behaves, what it must follow, and provides context or instructions.
- **Human message:** input or requests from the user.
- **AI message:** output generated by the model, including the reply content, tool calls and related metadata.
- **Tool message:** the result of executing a tool call, sent back to the model for further processing.

Looking back at the agent loop diagram above, you'll notice the AI message carries the *action*, while the Tool message is the *observation*.

### I.4. Tools — The Agent's Hands

However brilliant a brain is, without hands and feet it can only talk. A **Tool** is a function that performs a specific task with clearly defined inputs and outputs, letting the agent reach out into the world: fetching real-time data, executing code, querying databases or performing external actions.

The division of labor is clear: **the model decides** when to call a tool and with which arguments, based on the conversation context; **the system executes** the tool and returns the result so the model can keep reasoning.

Not every tool is a simple question-and-answer. LangChain supports several kinds of tools:

- **Information-returning tools:** query or process data and return the result to the model.
- **State-updating tools:** modify data in the agent's state.
- **Runtime-writing tools:** write information to streams or logging/tracking mechanisms during execution.
- **Command-returning tools:** return a `Command` that asks the runtime to apply changes or route to the next step while the graph is running.
- **Tools using `ToolRuntime`:** receive extra data and resources from the runtime, such as `state`, `context`, `store` and more, rather than only the arguments provided by the model.

The last two are an interesting bridge: a tool isn't just a plain function — it can "see" and "steer" the very environment the agent runs in.

### I.5. Memory — So Your Agent Doesn't Have a Goldfish Brain

Our agent can now think and act, but if it forgot everything after each turn, the experience would be terrible. **Memory** is the mechanism that lets an agent store and use information from previous interactions, so it can maintain context, absorb feedback and adapt to users' needs and preferences.

Two concepts to know:

- **Short-term memory:** lets the application remember previous interactions within a single thread or conversation.
- **Thread:** a sequence of interactions belonging to the same session or conversation, used to organize and maintain context.

But remembering more isn't always better. Even with a large context window, an overly long conversation can degrade quality, increase response time and drive up cost. That's why applications often **delete, trim or summarize** old information — keeping only what's needed and dropping what has lost its value.

### I.6. Streaming — Don't Make Users Wait

An agent may need to call several tools and reason through multiple rounds before producing a result. If users stare at a blank screen the whole time, they'll assume the app has frozen. **Streaming** fixes this: the application receives and processes results piece by piece as they're produced, instead of waiting for the entire process to finish.

LangChain supports streaming at several levels:

- **Token/Message streaming:** receive pieces of the model's answer in real time.
- **Tool message streaming:** follow results or output produced while a tool is executing.
- **Event streaming:** follow events during agent execution — model start/end, tool called, tool returned, state updated.

The result is a significant drop in *perceived latency*, and the application can display or process results while the agent is still working.

### I.7. Structured Output — When Output Must Be Machine-Readable

Streaming serves humans, but often the "reader" of the result is… another piece of code. Free-form text then becomes a burden: you have to parse it, guess at it, and it breaks easily. **Structured Output** lets the agent return data in a predefined structure and format.

This way, the application can use the result directly without re-parsing text. Data can be represented as a **JSON object**, a **Pydantic model** or a **dataclass** — very handy for plugging an agent into downstream processing pipelines.

### I.8. Human-in-the-Loop — Humans Keep the Final Say

The more power you give an agent, the more control matters. Would you want an agent to delete data or send emails on your behalf without asking first? Probably not. **Human-in-the-Loop (HITL)** is the mechanism that lets humans step into an agent's execution — especially for actions that need to be **approved, rejected or edited** before they happen.

With HITL, the agent can pause execution, wait for a human decision, then continue based on it. It's commonly used to control tools or actions that affect data and external systems.

---

## II. LangGraph — When Your Agent Needs a Map

By now we have an agent that can think, act, remember and ask for permission. But real-world problems are rarely a single simple loop: there are multi-step processes, many branches, multiple cooperating agents, and the need to pause midway and resume tomorrow. That's when **LangGraph** takes the stage.

**LangGraph** is a library for building agents, workflows and multi-agent systems, providing mechanisms to manage an application's execution, state and control flow. With LangGraph you can build systems with many processing steps, multiple cooperating agents, and the ability to remember state, pause and resume execution.

### II.1. State — The Workflow's Working Memory

Everything in LangGraph revolves around **State** — the set of data describing the current state of a workflow or agent at a point during execution. State is read and updated by nodes as the workflow runs, so later steps know exactly where the system is and what data it has.

Think of state as a shared logbook passed from station to station: each station reads it, adds its own entry, and passes it on.

### II.2. Nodes and Edges — The Stations and the Roads

So who reads and writes that logbook, and which route does it travel? That's the job of nodes and edges:

- **Node:** a processing unit in the graph that performs a specific task such as calling a model, executing a tool or processing data. Nodes can read and update state.
- **Edge:** defines the transitions between nodes — which node runs next.
- **Conditional Edge:** an edge with a condition, choosing the next node based on the current state or processing result.

Put together, a LangGraph workflow is a **graph**: nodes do the work, edges lay out the path either in sequence or by condition, and state is continuously read and updated until the workflow completes. In fact, the agent loop from section I.1 is just a special graph: a model node, a tools node, and a conditional edge deciding "call another tool or return the result".

### II.3. Memory — Save It to Keep Going

The workflow runs — but what if the process is interrupted halfway, or the user comes back a week later? LangGraph solves this with two pieces:

- **Checkpoint:** saves the graph's state at points during execution, allowing state to persist across runs, resuming from a previous state, and forming the foundation for mechanisms such as Human-in-the-Loop.
- **Store:** long-term storage **outside** the state of a single run, letting the application save and retrieve information across threads or across different runs.

On top of these two pieces, **Memory** in LangGraph is built so the system can retain the information it needs — both within one interaction and across many executions. In short: checkpoints remember "how far we got", the store remembers "what to carry along for the long run".

### II.4. Interrupt — A Deliberate Pause Button

Thanks to checkpoints, LangGraph can do something very valuable: stop safely.

- **Interrupt:** pauses the graph at a specific point and waits for data or a decision from outside. Once it receives what it needs, the graph resumes from the saved state.
- **Human-in-the-Loop (HITL):** uses `interrupt` itself to let humans intervene in execution — confirming, rejecting or editing an action before the graph moves on.

This is where LangChain and LangGraph click together: the HITL mechanism from section I.8 is made possible by the checkpoint + interrupt duo underneath.

### II.5. Five Steps to Build a Workflow

With all the concepts in hand, it's time to pull them into a practical process. When building a workflow with LangGraph, you can follow 5 steps:

1. **Break the workflow down into distinct processing steps** — identify the steps needed to complete the whole task.
2. **Define the task and tools for each step** — what each step does, and whether it needs a model, a tool or some processing logic.
3. **Design the State** — determine what data must be stored and updated throughout execution.
4. **Design the Nodes** — build a node for each step and specify how each node reads, processes and updates the State.
5. **Connect the Nodes with Edges** — lay out the execution flow, including both sequential transitions and the conditions that decide the next node.

Notice the order: we think about the **problem** first, then the **data** (state), and only then the **code** (nodes, edges). Designing state carefully from the start makes every later step much easier.

## III. Hands-on Practice

All the demo code for the concepts in this post lives in the [**XTcode3101/DemoLangchain**](https://github.com/XTcode3101/study-langchain) repo, which contains two notebooks:

- [`DemoLangChain.ipynb`](https://github.com/XTcode3101/DemoLangchain/blob/main/DemoLangChain.ipynb): Model, Agent, Tool, Memory, Streaming, Structured Output, Human-in-the-loop.
- [`DemoLangGraph.ipynb`](https://github.com/XTcode3101/DemoLangchain/blob/main/DemoLangGraph.ipynb): State/Node/Edge, Conditional Edge, ToolNode, Checkpoint, Store, Interrupt, Streaming.

---

## Conclusion

Looking back over the journey, the picture is quite clear:

- **Agent = model + harness:** the model is the reasoning brain, while the harness (tools, memory, context, permissions…) turns it into a real working system.
- **LangChain** provides standardized building blocks — models, messages, tools, memory, streaming, structured output, HITL — to build agents quickly without locking into one provider.
- **LangGraph** lifts agents to the workflow level: state, nodes and edges model complex processes; checkpoints, store and interrupt make the system resilient, able to stop, wait and resume.
- When building a workflow, start by **breaking down the problem and designing the state**, then write nodes and connect edges.

If your problem is just an agent calling a few tools, LangChain is enough. When you need many steps, many branches, multiple agents, or human approval midway, LangGraph will be a trustworthy companion.

Thanks for reading this far! What about you — what are you using LangChain/LangGraph for, and what "stumbles" have you hit when designing state or handling memory? Let's share!

---

## References

- [LangChain Docs](https://docs.langchain.com/)
- [LangChain overview](https://docs.langchain.com/oss/python/langchain/overview)
- [LangGraph overview](https://docs.langchain.com/oss/python/langgraph/overview)
