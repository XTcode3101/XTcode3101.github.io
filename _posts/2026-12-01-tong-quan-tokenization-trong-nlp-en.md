---
title: "Tokenization in NLP: From BPE and WordPiece to Unigram"
description: "Demystifying Tokenization in LLMs: its role in Scaling Laws, the 3 core subword algorithms (BPE, WordPiece, Unigram), and how modern libraries implement them."
date: 2026-12-01 07:35:00 +0700
categories:
  - AI & Agent
  - LLM
tags:
  - tokenization
  - bpe
  - wordpiece
  - unigram
  - nlp
  - llm
pin: false
toc: true
---

Hello, fellow tech enthusiasts! Before a Large Language Model (LLM) can reason, write code, or answer questions, it has to solve a deceptively simple yet foundational problem: turning messy human text into numbers a computer can operate on. That process is **Tokenization**. Today, let's walk from the earliest text-splitting strategies through the three classic subword algorithms (**BPE**, **WordPiece**, **Unigram**), and uncover why BPE dominates almost every production LLM today.

---

## 1. The Role of Tokenization in NLP

At its core, **Tokenization** is the process of splitting text into smaller units called **tokens**. Its goal is to turn string data into numerical data by mapping each token to a unique integer ID — the collection of these mappings forms the **Vocabulary (Vocab)**.

Although it may look like a minor preprocessing step, Tokenization directly shapes how a model understands vocabulary, input sequence length, memory usage, training speed, and inference latency. Especially through the lens of **Scaling Laws** — where model performance scales predictably as we expand parameter count, training data, and compute — Tokenization directly governs the volume of **training data (measured in tokens)**. A good tokenizer **shortens sequence length** while **preserving semantic meaning** inside each token.

### Three Basic Approaches and Their Limits

Before subword algorithms became standard, NLP relied on three basic approaches:

- **Word-level tokenization**: splits sentences by words and whitespace (e.g., `"I love NLP"` → `["I", "love", "NLP"]`). Problem: it cannot handle *Out-of-Vocabulary (OOV)* words, and vocabulary size balloons rapidly.
- **Character-level tokenization**: splits down to individual characters (e.g., `"NLP"` → `["N", "L", "P"]`). This eliminates OOV words, but sequences become much longer and semantics become harder to learn.
- **Rule-based tokenization**: splits text using handcrafted rules and dictionaries (e.g., `"don't"` → `["do", "n't"]`). Problem: hard to scale and heavily dependent on language-specific rules.

### Core Techniques When Building a Vocabulary

Whichever strategy we choose, building a language model vocabulary involves four essential engineering pieces:

- Implementing **`encode`** (converting tokens to token IDs) and **`decode`** (converting token IDs back to text).
- Handling unknown words absent from the vocabulary (typically mapped to `<unk>`).
- Adding special structural and batching tokens such as `<eos>` (end of sequence), `<pad>` (padding), etc.
- Bounding vocabulary size to fit the task — most commonly by filtering on token frequency.

So how do we avoid both the massive vocabularies of Word-level tokenization and the painfully long sequences of Character-level tokenization? The answer is **Subword Tokenization** — led by its most famous representative, **BPE**.

---

## 2. BPE (Byte Pair Encoding)

**BPE (Byte Pair Encoding)** is a *subword tokenization* algorithm used to construct vocabularies, and is currently the most widely adopted tokenizer algorithm (used in GPT-2, GPT-3, and beyond). Its core idea is remarkably clean: repeatedly find the **most frequent adjacent pair of tokens** and **merge** them into a single new token.

### The Four Steps of BPE

- **Input**: a text *corpus* and a desired number of merges (or target `vocab_size`).
- **Output**: the **Vocabulary** and an ordered list of **Merge rules**.

Training BPE proceeds in 4 steps:

1. **Step 1**: Split every word into individual characters and append an end-of-word symbol (commonly `</w>`). For example:
   - `low` → `l o w </w>`
   - `lower` → `l o w e r </w>`
   - `newest` → `n e w e s t </w>`
   - `widest` → `w i d e s t </w>`
2. **Step 2**: Count frequencies of all adjacent token pairs — such as `(l, o)`, `(o, w)`, `(w, </w>)`, `(e, s)`, `(s, t)`...
3. **Step 3**: Pick the most frequent pair and merge it. Suppose `("e", "s")` appears most often; we merge `e s` → `es`.
4. **Step 4**: Repeat Step 2 and Step 3 until reaching the target merge count or `vocab_size`.

At *inference* time, we no longer count corpus statistics — we simply apply the learned **merge rules** in order to tokenize new text.

### Pros and Cons of BPE

BPE is popular thanks to a strong set of practical advantages:

- Drastically reduces OOV issues while keeping vocabulary size compact, striking a clean balance between words and characters.
- Captures word morphology (prefixes, suffixes), is easy to implement, and tokenizes very fast.
- With **Byte-level BPE** (operating on raw UTF-8 bytes rather than characters before merging): handles multilingual text smoothly, deals effortlessly with emojis, source code, and URLs, and avoids Unicode errors or malformed input crashes.

However, BPE also has downsides:

- Greedy local frequency merges do not guarantee global optimality.
- Strongly dependent on the training corpus, tricky to debug, and unable to adapt automatically to new domains after training.
- Traditional character-level BPE struggles with multilingual corpora, while Byte-level BPE can produce awkward byte-fragment tokens.

---

## 3. WordPiece

If BPE is the signature tokenizer of the GPT family, **WordPiece** is closely tied to encoder models like **BERT** and **ALBERT**. A classic WordPiece example splits `"playing"` into `["play", "##ing"]` (where `##` marks a continuation subword inside a word).

Unlike BPE, which simply counts raw pair frequency, WordPiece chooses the subword pair that **maximizes the likelihood of the training corpus** upon merging.

### The WordPiece Algorithm

1. **Step 1**: Initialize the vocabulary by splitting all words into individual characters.
2. **Step 2**: Evaluate candidate merges and pick the pair that yields the largest increase in corpus *likelihood* — favoring pairs that co-occur frequently relative to how often their parts appear independently:

![WordPiece merge scoring formula based on joint probability over marginal probabilities](../assets/img/posts/tok-wordpiece-likelihood.png)
*WordPiece rewards pairs whose joint occurrence far exceeds the product of their individual frequencies.*

3. **Step 3**: Repeat until reaching the target vocabulary size.

At *inference* time, WordPiece does not replay merge rules; instead, it uses **greedy longest-match-first** lookup from the start of each word.

### Pros and Cons of WordPiece

- **Pros**: effectively reduces OOV, often produces more semantically meaningful splits than BPE, and handles rare words better.
- **Cons**: more complex to train than BPE, slower vocabulary construction, and still heavily corpus-dependent.

---

## 4. Unigram

Taking the exact opposite direction from BPE and WordPiece (which build bottom-up by merging), **Unigram** — used in **T5** and **XLNet** — works top-down: start from a **very large initial vocabulary**, then **iteratively prune** the least important tokens.

### The Unigram Algorithm

1. **Step 1**: Build a large initial seed vocabulary containing many candidate subwords and splits (e.g., for `"playing"`: `play + ing`, `pl + ay + ing`, `p + l + a + y + ing`, `playing`, `play`...).
2. **Step 2**: Assign probabilities to every token in the vocabulary.
3. **Step 3**: Optimize token probabilities over the corpus (typically via EM) by selecting segmentations that maximize overall corpus probability:

![Unigram corpus probability optimization over candidate tokenizations](../assets/img/posts/tok-unigram-prob.png)
*Unigram measures each token's value by how much removing it would hurt total corpus likelihood.*

4. **Step 4**: Recompute token probabilities and prune the lowest-impact tokens (those whose removal reduces corpus likelihood the least), repeating until reaching the target vocabulary size.

At *inference* time, Unigram uses **Dynamic Programming (the Viterbi algorithm)** to find the highest-probability token sequence for a given input.

### Pros and Cons of Unigram

- **Pros**: supports multiple valid segmentations per word (enabling *subword regularization* during training) and tends to align better with morphology/semantics than BPE.
- **Cons**: slower training, higher memory usage, and more complex inference than BPE.

---

## 5. Algorithm Comparison and Real-World Adoption

Looking across modern LLMs reveals an interesting split among major labs:

- **Models using BPE**:
  - *Encoder-Only*: RoBERTa
  - *Decoder-Only*: GPT family (GPT-2, 3, 4, 5), Claude, Qwen, Grok
- **Models using Unigram**:
  - *Decoder-Only*: Gemini, Mistral, Llama, PaLM, Gemma
  - *Encoder-Decoder*: T5, mT5
- **Models using WordPiece**:
  - *Encoder-Only*: BERT, DeBERTa

A few clear takeaways emerge:

- *Decoder-only* and commercial *production* models overwhelmingly use **BPE** or **Unigram (via SentencePiece)**.
- Research models and *Encoder-Decoder* architectures frequently favor **Unigram** — Google and Meta often lean toward Unigram for its flexibility, cleaner segmentation, and strong multilingual behavior.
- **WordPiece** is rarely chosen for new architectures today.

### Why Does BPE Dominate in Production?

Even though Unigram is probabilistically elegant, **BPE** remains the top choice in production systems for six pragmatic reasons:

- Fast, straightforward training.
- Easy to optimize aggressively with caching, Rust, or C++.
- Easy to debug because merging is **deterministic** — every input maps to one unique segmentation path.
- Requires minimal preprocessing.
- Robust across diverse domains (natural prose, code, logs, URLs).
- Semantic stability is already good enough without paying extra optimization complexity.

### Tooling Comparison: HuggingFace Tokenizers vs. SentencePiece vs. tiktoken

In day-to-day engineering, **HuggingFace's BPE** (`tokenizers`) is widely adopted thanks to three advantages:

- Written in **Rust** with strong parallelism — faster than C++-based **SentencePiece** and close to OpenAI's **tiktoken**.
- Highly modular thanks to a clean **4-stage pipeline**: `normalizer → pre-tokenizer → model → post-processor`. By contrast, `tiktoken` mainly serves as a fast tokenizer for OpenAI's fixed encodings, while `SentencePiece` operates largely as an end-to-end black box.
- Character-level BPE in HuggingFace is simple and transparent, making it easy to control both for classic NLP tasks and custom LLM pretraining.

---

## Conclusion

Tokenization is far more than "chopping strings into IDs" — it sets the ceiling for efficiency and representation quality across an entire LLM:

- **Word-level** hits OOV walls, **Character-level** explodes sequence length — **Subword Tokenization** is the sweet spot.
- **BPE** wins on simplicity, speed, and determinism; **WordPiece** merges by *likelihood*; and **Unigram** prunes top-down with a principled probabilistic model.
- Understanding HuggingFace's 4-stage pipeline and Byte-level BPE gives you full control from dataset preparation to LLM pretraining.

To get hands-on building tokenizers and pretraining a Qwen-style model from scratch, check out the practice repo below!

---

## Read Next

- **Next post:** [What Is Attention?](./2026-12-01-attention-la-gi-en.md) — Once text is converted into Token IDs, how do tokens "look at" and connect context with one another, from Additive and Self-Attention to GQA and Flash Attention?
- **Part 3 of the series:** [Positional Encoding: From Sinusoidal and RoPE to Long Context Scaling and Qwen 2.5](./2026-12-01-positional-encoding-tu-sinusoidal-rope-den-long-context-va-qwen25-en.md) — Injecting word order into Transformers and assembling a complete Qwen 2.5 block.

---

## References

- [Hands-on Practice Repo: study-pretrain-qwen (GitHub)](https://github.com/XTcode3101/study-pretrain-qwen)
