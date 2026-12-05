---
title: "Pi Durable: Agents That Survive Crashes and Interruptions"
description: "Exploring Earendil Works' Pi Durable: Harness, Conversation, Scheduler, Session and Storage, atomic commits, crash recovery and practical deployment notes."
date: 2026-12-05 09:30:00 +0700
categories:
  - AI & Agent
  - Coding Agent
tags:
  - pi-durable
  - durable-execution
  - agent-harness
  - scheduler
  - crash-recovery
pin: false
toc: true
media_subpath: /assets/img/posts/
---

Hello, fellow tech enthusiasts! After the post on the Pi Coding Agent architecture, today we move on to an interesting sibling: **Pi Durable** (`@earendil-works/pi-durable`), also built by **Earendil Works**. It is a harness that makes agents resilient: progress is saved step by step, so even if the process dies midway, the application can reopen the conversation and carry on. The package is currently at version 1.7.0 and is still marked **Experimental**, meaning the API may change between releases.

---

### I. What is Pi Durable for?

Pi Durable is a **harness** that helps an application manage conversations (`Conversation`), orchestrate the agent's work and persist progress into `Storage`.

Compared with Pi Coding Agent, the focus is clearly different. In Pi Coding Agent, the focus is the loop of interaction with the model. In Pi Durable, the focus is the **conversation** and the work happening inside it.

A conversation can contain many **runs**. Each run starts when the agent receives an input and ends when there is a result for that turn. Within a run, the harness orchestrates one or more `Task`s, for example a task that calls the model, a task that executes a tool, then a task that calls the model again with the tool's result.

#### When should you use Pi Durable?

Pi Durable fits when an agent needs to **resume work after an interruption**. With durable storage, the application can reopen a conversation and continue from the saved progress. A few typical situations:

- **A single step takes a very long time**: for example crawling, or batch-processing documents.
- **A very long gap between two steps**: for example an AI reminder or an AI interviewer.
- **Work made of many steps**: for example an agent that analyzes the market, then writes a report, then proposes options.
- **Many tasks to handle concurrently**: for example an agent that sends reminders while also handling email.

Now that we know what it is for, the next question is which parts under the hood make this resilience possible.

### II. Pi Durable architecture

The Pi Durable harness manages conversations and orchestrates the work inside each one. Two main components support it:

- The **Scheduler** decides which tasks can run.
- The **Session** groups the changes that must be written together, and **Storage** persists them so the application can reopen the conversation and continue.

The diagram below shows the big picture of how these components connect.

![Overall architecture of Pi Durable](pid-architecture.png)
*Harness, Scheduler, Session, Writer and Storage working around a conversation.*

#### How does a run that calls a tool unfold?

To see how the pieces work together, let's follow a concrete run. In the example below, A and C are two `GenerationTask`s responsible for two model calls. B is a `ToolTask` that executes the request the model made in the first turn.

![A run with a tool call: A, B, C](pid-run-with-tool.png)
*The A → B → C task chain in a run that calls a tool.*

Following the diagram, there are 5 steps:

1. **The application sends input to the conversation.** When the conversation is idle, the Session writes the message and creates task A in the same commit to start the run. When the conversation is busy, new input goes into a queue by default.
2. **The Scheduler runs A.** After receiving the commit notification, the Scheduler sees that A is eligible to run. A builds the context from the conversation history, prepares the tool list and sends a request to the model.
3. **The model requests a tool call.** In a single commit, A saves the model's request, creates task B and moves itself to `waiting`. The Scheduler gets notified and runs B.
4. **B writes the result, A continues.** B executes the tool and writes the result into the conversation. When B completes, the Scheduler wakes A. A creates task C to handle the next model call, then finishes.
5. **C calls the model with B's result.** The Scheduler runs C. By now, the context sent to the model already contains the tool result. If the model gives a final answer, C writes it as an `entry` in the conversation and ends the run. The application receives the entry's ID to read its content.

Notice that at every step, state is written through a commit. So how is a commit actually saved and recovered? That is the most interesting part.

#### From a single commit to recovery

The figure below walks through the journey of a commit, from being batched up to the system restarting and restoring unfinished tasks.

![From atomic commit to crash recovery](pid-commit-recovery.png)
*The Session batches, the Writer pushes down to Storage, the Scheduler recovers tasks on reopen.*

1. **The Session groups the changes to be written together.** For a regular commit with data to write, the Session creates a `Tx`. A batch can include new entries, new tasks, task state changes or checkpoints, and edited document content. The Session hands the batch to the Writer.
2. **The Writer sends data down to Storage.** Each write can include several waiting batches (group commit). Storage writes each batch atomically and confirms it with its own sequence number `seq`. For a regular commit, the Session receives the confirmation first and only then notifies the Scheduler and watchers.
3. **The Scheduler recovers unfinished tasks.** When the application calls `Harness.open()` in write mode, the Scheduler loads the tasks that have not finished. A task still in `running` is moved back to `pending`, keeps its saved checkpoint and has its `restarts` counter incremented. Then `Harness.resume()` turns the Scheduler on so eligible tasks continue under the corresponding recovery rules.

Thanks to the "write first, notify after" rule, nobody sees a change that Storage has not saved. That is also the foundation of recoverability.

#### Watching one conversation from multiple interfaces

Another benefit of this design is that several interfaces can "watch" the same conversation. Each interface calls `conversation.watch()`, renders the initial state from `watch.value`, then calls `watch.start()` to receive subsequent changes. The interface reads `entries` to show the conversation history and `docs["pi.live"]` to show progress. With *deferred commit*, a watcher can see progress before Storage has finished writing.

While watching, the user can send a `steer` to redirect the current run, or queue a `follow-up` for the next turn.

![Several interfaces watching one conversation](pid-watch.png)
*Several interfaces watching a conversation, with steer and follow-up.*

Now that we understand the internal mechanism, let's stand on the application side to see how the whole flow is used in practice.

### III. The flow from the application's side

The diagram below shows how an application reopens the harness, lets unfinished work continue, and sends requests through a conversation. Once the Scheduler is on, the application can accept input while old tasks keep running.

```mermaid
flowchart TD
    A([Application starts]) --> B["1. Prepare the registry<br/>Install the needed extensions and tools"]
    B --> C["2. Open the Harness with Storage, models, registry and env<br/>Durable Storage examples: SQLite, JSONL and Durable Object"]
    C --> D{Root conversation exists?}
    D -- No --> D1[Create the conversation]
    D -- Yes --> D2[Reopen the saved conversation]
    D1 --> E[Assign a model to the conversation]
    D2 --> E
    E --> F["3. Turn on the Scheduler with harness.resume()"]

    F --> G[Continue eligible tasks from saved checkpoints]
    G --> G2{For a tool interrupted after its intent was written,<br/>are both replay policies safe?}
    G2 -- Yes --> G3[Allow the tool to run again]
    G2 -- No --> G4["Return an interrupted error to the model<br/>so the model decides the next step"]

    F --> H["4. Send input with submit() and a requestId"]
    H --> I{requestId already in the conversation?}
    I -- Yes --> I1[Return the existing submission]
    I -- No --> I2[Record the new request in one atomic commit]
    I1 --> J["Call wait() on the submission"]
    I2 --> J
    J --> K([Receive the result])
```

#### Things to remember when deploying

- **Resending a request after a lost connection.** The client reuses the same `requestId` in the same conversation. The harness returns the submission it already recorded, even if the request is still queued.
- **Preparing the environment for tools.** The registry holds definitions installed by extensions, such as the `read` tool in the README. The application must reload the tools that unfinished tasks still use. On each call, the `env` function provides the execution environment (`ExecutionEnv`) so the tool knows where to read files or run commands.
- **Distinguish model retry from tool replay.** If the process stops in the middle of a model request, that request may be resent according to the retry policy. If a tool had written its intent before being interrupted, running it again requires both the saved policy and the current policy to be `safe`. For external side effects, the receiving service must guarantee idempotency to avoid performing the same operation twice.
- **Sharing state through `Document`.** The agent can store a to-do list, plan or progress in a document. Later turns and the interfaces can all read this data.

### Hands-on with Pi Durable

The best way to remember is still to run it yourself. I've gathered the hands-on material, the report and a curated list of resources into a public repo: [XTcode3101/study-pi-durable](https://github.com/XTcode3101/study-pi-durable).

A suggested path:

1. Read the [Pi Durable README](https://github.com/earendil-works/pi/blob/main/packages/durable/README.md) (Quick Start and Concepts) to get the framework.
2. Read the [`docs/spec.md` specification](https://github.com/earendil-works/pi/blob/main/packages/durable/docs/spec.md) to understand the Session, Storage and Task contracts and the commit rules.
3. Run a sample agent with `Harness.open`, `root()`, `submit()` and `wait()` following the Quick Start, then kill the process midway and reopen it to observe recovery.
4. For real operation, see how to run Pi Durable in [Hatchet](https://docs.hatchet.run/cookbooks/pi-durable-coding-agent). Note that Pi Durable has no cross-process locking, so each storage needs exactly one owner.

### References

**Official documentation**

- [README of @earendil-works/pi-durable](https://github.com/earendil-works/pi/blob/main/packages/durable/README.md) (v1.7.0).
- [docs/spec.md](https://github.com/earendil-works/pi/blob/main/packages/durable/docs/spec.md): the normative spec for Session, Storage and Task.
- [docs/group-commit.md](https://github.com/earendil-works/pi/blob/main/packages/durable/docs/group-commit.md): the Writer's group commit design.
- [CHANGELOG.md](https://github.com/earendil-works/pi/blob/main/packages/durable/CHANGELOG.md): breaking changes between versions.
- [docs/suspendable](https://github.com/earendil-works/pi/tree/main/packages/durable/docs/suspendable): suspendable tasks, the basis of sleep/wait in tools.
- [earendil-works/pi repo](https://github.com/earendil-works/pi) (monorepo, Pi Durable lives in `packages/durable`).

**Hands-on guides**

- [Durable Coding Agent, Hatchet Docs](https://docs.hatchet.run/cookbooks/pi-durable-coding-agent).
- [Pi, Cloudflare Agents docs](https://developers.cloudflare.com/agents/harnesses/pi/) and the [2026-10-02 changelog](https://developers.cloudflare.com/changelog/post/2026-10-02-pi-harness/).
- [How to build agents that survive crashes with Pi Durable](https://flaviocopes.com/pi-durable/) by Flavio Copes.
- [Scheduling Work with Pi, Vercel Docs](https://vercel.com/docs/schedules/agents/pi): this is Vercel's `durable-harness/pi`, different from Pi Durable's own Scheduler.

**Analysis and discussion**

- [making every harness durable](https://vercel.com/blog/making-every-harness-durable), Vercel.
- [What Durable Agent Harnesses Actually Guarantee: Pi Durable in Context](https://redreamality.com/blog/pi-durable-agent-harness-durable-execution/).
- [Pi Durable, Explained, Pi Pocket](https://tannermidd.github.io/pi-pocket/durable.html).
- [Hacker News discussion](https://news.ycombinator.com/item?id=49925969).

---

### Conclusion

In short, Pi Durable turns an agent that "runs in one go and loses everything on error" into a system that can stop and pick up again:

- The **Harness** manages conversations, the **Scheduler** decides which task runs, and the **Session** and **Storage** persist progress.
- Every commit is **atomic** and is only announced after Storage has saved it.
- After a crash, `running` tasks go back to `pending`, keep their checkpoint and increment `restarts`.
- `requestId` makes resending requests safe, while replay policy and idempotency keep a tool's external side effects under control.

If your agent has to run long, in many steps, or with long gaps, Pi Durable is well worth trying, but remember the package is still Experimental. And you? How do you handle agents getting interrupted midway? Share your thoughts in the comments, and see you in the next post!
