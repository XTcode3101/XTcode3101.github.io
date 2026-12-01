---
title: "What Is Attention?"
description: "The evolution of Attention in Transformers: Additive, Self-Attention, Multi-Head, Causal, Cross, Disentangled, GQA, Sliding Window, and Flash Attention."
date: 2026-12-01 07:36:00 +0700
categories:
  - AI & Agent
  - LLM
tags:
  - attention
  - self-attention
  - transformer
  - gqa
  - flash-attention
  - llm
pin: false
toc: true
---

Hello, fellow tech enthusiasts! If [Tokenization](./2026-12-01-tong-quan-tokenization-trong-nlp-en.md) is the gateway turning raw words into numerical IDs, **Attention** is the "heart" that lets a language model understand which words connect to which across a vast sea of context. Starting from neural machine translation in 2014 and taking center stage with the Transformer in 2017, Attention has kept evolving to become both smarter and far more memory- and compute-efficient on GPUs. Today, let's trace that full journey — from **Additive Attention** and **Self-Attention** all the way to **GQA**, **Sliding Window**, and **Flash Attention**.

---

## I. Foundational Attention Mechanisms

### 1. Additive Attention

The Attention story took off in 2014 when **Additive Attention** (Bahdanau Attention) unlocked dramatic gains in *Neural Machine Translation (NMT)*.

Before Attention, RNN-based Encoder–Decoder translation models operated under a tight constraint:

- The **Encoder** read the entire source sentence and compressed everything into a **single fixed-length vector**.
- The **Decoder** generated the entire target sentence solely from that one compressed vector.

![Classic RNN sequence-to-sequence translation model with Encoder RNN and Decoder RNN](../assets/img/posts/attn-additive-overview.png)
*Classic RNN seq2seq compresses the entire source sentence into a single fixed initial state.*

This quickly ran into two major bottlenecks: for long sentences, cramming everything into one vector loses critical detail (**information bottleneck**); meanwhile, the Decoder had no way of knowing which part of the source sentence was relevant at each generation step.

The **core idea** of Additive Attention is remarkably natural: instead of squashing the whole sentence into one static vector, at every output step the Decoder **"looks back" across the entire input** and assigns dynamic importance weights to each token.

![Decoder looking back at all Encoder hidden states to compute attention weights](../assets/img/posts/attn-additive-decoder-lookback.png)
*Instead of relying on a single static vector, the Decoder actively queries the full sequence of Encoder hidden states.*

Mechanically, let the Encoder hidden states be `h_1, h_2, ..., h_n`, and the current Decoder state be `s_t`. The process unfolds in 3 steps:

**Step 1 — Alignment scoring**: pass each pair `(s_t, h_i)` through a small neural network (*additive scoring*) to measure compatibility:

![Compatibility score formula between Decoder state and Encoder hidden state](../assets/img/posts/attn-additive-score.png)
*Energy score e_ti reflects how relevant source token i is when generating output step t.*

**Step 2 — Normalize into weights**: apply `softmax` to turn raw scores into **attention weights** summing to 1:

![Softmax formula normalizing scores into attention weights](../assets/img/posts/attn-additive-softmax.png)
*Softmax converts raw alignment scores into a probability distribution over source positions.*

**Step 3 — Build the context vector**: take the weighted sum of Encoder hidden states to form the **context vector** `c_t`:

![Context vector formula as weighted sum of Encoder hidden states](../assets/img/posts/attn-additive-context.png)
*Context vector c_t is a dynamic summary tailored specifically to decoding step t.*

Finally, the Decoder combines `c_t` and `s_t` to predict the next word. Additive Attention broke the *information bottleneck* of classic seq2seq and paved the way for every Attention variant that followed.

### 2. Self-Attention

From "Decoder looking at Encoder", researchers asked a bolder question: why shouldn't tokens **within the same sequence** attend to one another directly to build richer contextual representations? That is **Self-Attention** — the mechanism allowing every token in a sequence to attend to all other tokens in the same sequence, forming the core of the Transformer.

#### Warm-Up: Simple Self-Attention Without Trainable Weights

Before introducing learnable weight matrices, let's see how **Simple Self-Attention** works using pure dot products between token embeddings (using the sentence `"Your journey starts ... step"`, focusing on the second token `x^(2)`):

![Simple Self-Attention overview computing context vector z2 from input embeddings](../assets/img/posts/attn-simple-self-1.png)
*Each output context vector z^(2) is a weighted combination of all input embeddings.*

**Step 1 — Compute attention scores**: treat `x^(2)` as the query and take dot products against every token `x^(1), ..., x^(T)` to measure similarity `ω`:

![Computing attention scores via dot product between query x2 and input tokens](../assets/img/posts/attn-simple-self-2.png)
*Tokens pointing in a similar direction to x^(2) receive higher raw scores ω.*

**Step 2 — Normalize weights**: pass the `ω` scores through `softmax` to obtain weights `α` in `[0, 1]` that sum to 1:

![Normalizing attention scores omega into attention weights alpha via softmax](../assets/img/posts/attn-simple-self-3.png)
*Normalization keeps attention weights well-behaved across any sequence length.*

**Step 3 — Aggregate into the context vector**: multiply each input vector `x^(i)` by its weight `α_2i` and sum them up into `z^(2)`:

![Multiplying each input vector by its attention weight and summing into z2](../assets/img/posts/attn-simple-self-4.png)
*Context vector z^(2) now blends information from the entire sentence, weighted toward tokens most relevant to "journey".*

#### Full Self-Attention with Query – Key – Value

The parameter-free version above is rigid because every token uses the exact same vector for both "asking" and "answering". In a standard Transformer, each token embedding `x_i` is projected into **three learnable vectors**:

- **Query (`Q`)**: the search vector when a token asks a question ("what am I looking for?").
- **Key (`K`)**: the index vector when a token advertises itself ("what information do I hold?").
- **Value (`V`)**: the payload vector carrying the actual information passed along.

![Projecting each token embedding into Query, Key, and Value vectors](../assets/img/posts/attn-self-qkv.png)
*Three weight matrices W_q, W_k, W_v let the model learn distinct roles for querying, matching, and passing content.*

Computation then proceeds in two clean stages:

**Step 1 — Compute scaled attention scores and normalize**: take the dot product between Query and Key, divide by `√d_k`, and apply `softmax`:

![Dot product between Query and Key to measure relevance](../assets/img/posts/attn-self-score.png)
*Raw compatibility is measured via the dot product Q_i · K_j.*

![Dividing by square root of d_k and normalizing with softmax](../assets/img/posts/attn-self-scaled-softmax.png)
*Scaled Dot-Product Attention keeps dot-product magnitudes bounded before entering softmax.*

Why divide by `√d_k`? When key dimension `d_k` is large, the variance of the dot product grows proportionally to `d_k`, pushing `softmax` into saturated regions where gradients vanish. Dividing by `√d_k` rescales the variance back to 1. The diagram below walks through computing scores `ω` from `q^(2)` and `k^(i)` and normalizing them into weights `α`:

![Computing attention scores from q2 and keys k followed by softmax normalization](../assets/img/posts/attn-self-variance-scale.png)
*From q^(2) and k^(i), the model computes raw scores ω and passes them through softmax to obtain attention weights α.*

**Step 2 — Aggregate Value vectors**: finally, take the weighted sum of all `V` vectors using those attention weights:

![Aggregating token information via weighted sum over Value vectors](../assets/img/posts/attn-self-weighted-v.png)
*Each output representation is a weighted linear combination of Value vectors.*

The diagram below completes the visual walkthrough on `"Your journey starts ... step"` — multiplying each value vector `v^(i)` by its attention weight `α_2i` and summing into `z^(2)`:

![Multiplying each Value vector by its attention weight and summing into context vector z2](../assets/img/posts/attn-self-matrix-formula.png)
*Context vector z^(2) is obtained by weighting each value vector and summing them together.*

Thanks to batched matrix multiplications, Self-Attention delivers **three major wins**: **parallel sequence processing** (no sequential RNN waiting), **long-range dependency modeling** (any two tokens interact in 1 hop), and greater flexibility than classic Additive Attention. The catch is **memory and compute scaling quadratically** at `O(N^2)` with sequence length — the exact bottleneck Flash Attention will tackle shortly.

### 3. Multi-Head Attention

With only a single `(Q, K, V)` projection, every linguistic relationship — syntax, subject–verb roles, coreference — gets squeezed into one shared attention space.

**Multi-Head Attention (MHA)** solves this by running multiple Self-Attention "heads" in parallel so the model can inspect the same sentence from several perspectives simultaneously. The head outputs are then concatenated and projected through `W^O`:

![Multi-Head Attention equations running parallel heads then concatenating and projecting via W_O](../assets/img/posts/attn-mha-heads.png)
*Each head owns independent W_i^Q, W_i^K, W_i^V projections before concatenation and final linear projection W^O.*

The diagram below illustrates a 2-head setup with `W_q1/W_q2`, `W_k1/W_k2`, `W_v1/W_v2`, producing context vectors `Z_1` and `Z_2` that merge into `Z`:

![Two-head Multi-Head Attention diagram combining Z1 and Z2 into combined context vector Z](../assets/img/posts/attn-mha-concat.png)
*Outputs from all representational subspaces are fused back into a unified representation.*

This gives three practical benefits: different heads specialize in different relationships (e.g., head 1 tracks local syntax while head 2 tracks semantic roles), training is **more stable** than a single large head, and **expressiveness** increases across multiple subspaces.

### 4. Causal Attention (Masked Self-Attention)

Bidirectional MHA lets every token see both left and right — great for encoders like BERT. But in *autoregressive* text generation (GPT-style models), letting an earlier token peek at future words would leak the ground-truth answer during training.

**Causal Attention** (or **Masked Self-Attention**) enforces causality: each token may attend **only to past tokens and itself**, never to the **future**.

Mechanically, an upper-triangular **mask** hides future positions before `softmax`. For sequence length `4`, visibility looks like:

```text
      j →
i ↓   1   2   3   4
    ----------------
1  |  ✓   x   x   x
2  |  ✓   ✓   x   x
3  |  ✓   ✓   ✓   x
4  |  ✓   ✓   ✓   ✓
```

First, we compute the raw attention score matrix `S = QK^T`:

![Initial attention score matrix formula S = QK^T](../assets/img/posts/attn-causal-mask.png)
*Matrix S holds raw pairwise scores across all token positions prior to masking.*

Next, we add mask matrix `M` (`0` for `j ≤ i` and `-∞` for future positions `j > i`) to `S` before `softmax`, driving attention probabilities on future tokens strictly to `0`:

![Causal Self-Attention formula adding mask M with 0 and negative infinity entries](../assets/img/posts/attn-causal-formula.png)
*Adding M before softmax zeroes out all probability mass on future positions.*

This prevents **information leakage** during training and mirrors left-to-right token generation.

### 5. Cross-Attention

Sometimes tokens don't just interact within a single sequence — we need a bridge between **two distinct information sources**. That is **Cross-Attention**: `Query (Q)` comes from one source (such as a Transformer Decoder), while `Key (K)` and `Value (V)` come from another (such as an Encoder).

![Cross-Attention formula noting Q comes from a different source than K and V](../assets/img/posts/attn-cross-attention.png)
*Cross-Attention uses the same Scaled Dot-Product formula, except Q and (K, V) originate from different spaces.*

Cross-Attention acts as conditional information retrieval across two representation spaces — whether two texts (machine translation) or two modalities (*multimodal* models querying image features from text).

---

## II. Improved Attention Variants

As LLMs scaled to tens of billions of parameters and tens of thousands of context tokens, vanilla Self-Attention and MHA hit bottlenecks in positional modeling, KV Cache memory, and compute cost. Three key variants emerged to address them.

### 1. Disentangled Attention (DeBERTa)

In the original Transformer, word *content* and *position* embeddings are summed right at the input layer, mixing both signals inside `Q` and `K` and blurring what a word means versus where it sits.

**Disentangled Attention** (introduced in **DeBERTa**) keeps *content embeddings* and *relative position embeddings* **separate**, modeling pairwise attention across three explicit terms: **content-to-content**, **content-to-position**, and **position-to-content**.

![Three separate score components in Disentangled Attention](../assets/img/posts/attn-disentangled-diagram.png)
*Separating content and position lets the model weigh semantic similarity and relative distance independently.*

Its full formulation is:

![Full Disentangled Attention equations with Qc, Kc, Vc, Qr, Kr](../assets/img/posts/attn-disentangled-formula.png)
*Content projections c and relative position projections r are computed separately and combined with scale factor sqrt(3d).*

Where:
- `Q_c`, `K_c`, `V_c`: content query, key, and value vectors.
- `Q_r`, `K_r`: relative position query and key vectors.

By cleanly decoupling semantics from sentence structure, Disentangled Attention sharpens dependency understanding, generalizes better to longer sentences, and excels on reasoning tasks.

### 2. Grouped Query Attention (GQA)

During autoregressive *inference*, **KV Cache** memory footprint and memory bandwidth quickly become the main bottleneck. In standard MHA, every head maintains its own `Q, K, V` projections, inflating RAM usage as context grows.

**Grouped Query Attention (GQA)** strikes a smart middle ground: **reduce the number of `K, V` heads** while keeping many **`Q` heads** — specifically, `Q` has `H` heads while `K, V` have only `G` heads (`G < H`), with groups of `Q` heads **sharing `K, V`**.

The intuition is clean: not every component needs identical diversity. `Q` represents diverse questions/perspectives, whereas `K, V` act as a lookup store that needs far less redundancy. GQA **slashes KV memory and bandwidth** and **accelerates token generation** with **minimal quality loss** — making it standard across **Llama, Mistral, Qwen, and DeepSeek**.

### 3. Sliding Window Attention (SWA)

For very long sequences, attending across every token is costly. **Sliding Window Attention (SWA)** restricts each token from "attending to the entire sequence" down to **"attending only to a local window"** around position `t`.

For example, with two-sided `window_size = 2`, token `t` only attends to `[t-2, t-1, t, t+1, t+2]`.

This cuts compute and memory while speeding up inference under the assumption that most critical context is local. The trade-off is weaker direct **long-range dependency** capture — distant information must hop across stacked layers. SWA has been used in models such as **Mistral 7B** and **Longformer**.

---

## III. Flash Attention: Hardware-Aware Exact Attention on GPUs

While GQA and SWA alter the Attention structure to save resources, **Flash Attention** asks a different question: *can we compute 100% exact standard Self-Attention while achieving massive speedups and linear `O(N)` memory?* The answer is **yes** — by designing around the GPU memory hierarchy.

### The Real Bottleneck Is GPU Memory I/O

GPU memory is organized into a steep hierarchy of bandwidth versus capacity:

![GPU memory hierarchy pyramid comparing bandwidth and capacity of SRAM, HBM, and CPU DRAM](../assets/img/posts/attn-flash-gpu-memory.png)
*On-chip GPU SRAM is blazingly fast (19 TB/s) but tiny (~20 MB), whereas HBM is large (40 GB) but much slower (1.5 TB/s).*

Standard Self-Attention materializes the full `N × N` matrix `S = QK^T`, writes it out to **HBM**, reads it back for `softmax` into `P` (`N × N`), writes `P` to **HBM**, and reads it again to multiply by `V`:

![Standard Self-Attention implementation reading and writing intermediate matrices to HBM](../assets/img/posts/attn-flash-standard-algo.png)
*Standard Attention incurs O(N^2) HBM storage and heavy back-and-forth HBM traffic.*

Both the `O(N^2)` operations and especially **repeated HBM memory accesses** throttle runtime. Earlier approximations (*Sparse* or *Low-rank* attention) traded away accuracy to cut FLOPs, yet often failed to beat standard attention in wall-clock speed because they ignored memory I/O (*I/O-awareness*).

![General exact Attention formula targeted by Flash Attention](../assets/img/posts/attn-flash-standard-formula.png)
*Flash Attention computes this exact formula without ever materializing the N × N attention matrix in HBM.*

### Two Core Techniques Bringing Memory Down to `O(N)`

Flash Attention achieves exact output in **`O(N)` memory** using two techniques: **Tiling** and **Recomputation**.

#### 1. Tiling (Blockwise Computation in SRAM)

Instead of processing full `Q, K, V` matrices at once, **Tiling** splits `Q, K, V` into **small blocks** loaded from **HBM into fast on-chip SRAM**.

The catch is `softmax`, which normally requires the row-wise maximum and sum across the **entire row**. Flash Attention solves this via *online softmax*, tracking two running statistics per block: `m` (running row max) and `l` (running rescaled exponential sum):

![Safe softmax decomposition on a single block using running max m and sum l](../assets/img/posts/attn-flash-tiling-softmax-1.png)
*Within each block, softmax is expressed via block maximum m(x) and normalizing sum l(x).*

When combining two blocks, `m` and `l` update exact rescaling factors on the fly without storing the full score matrix:

![Decomposing and rescaling softmax across concatenated blocks](../assets/img/posts/attn-flash-tiling-softmax-2.png)
*Tracking m and l lets Flash Attention accumulate exact outputs block by block right inside SRAM.*

#### 2. Recomputation (During the Backward Pass)

During training's *backward pass*, instead of saving the huge `N × N` attention matrix in HBM, Flash Attention stores only the output `O` plus lightweight `O(N)` statistics `(m, l)`, then **recomputes** blockwise scores `S` directly inside fast SRAM during backpropagation. Because SRAM math is vastly faster than HBM reads, recomputing is actually **faster** than reading saved matrices from HBM!

Algorithm 1 ties Tiling and online rescaling together across nested `K_j, V_j` and `Q_i` block loops:

![Algorithm 1 pseudocode of FlashAttention with tiled HBM-to-SRAM loops](../assets/img/posts/attn-flash-recomputation.png)
*All blockwise QK^T products, online softmax updates, and V multiplications stay on-chip in SRAM before writing O_i to HBM.*

### Four Standout Benefits of Flash Attention

- **Exact Attention with zero model architecture changes**: bit-for-bit equivalent mathematical formulation.
- **Substantial wall-clock speedup** by drastically cutting HBM reads and writes.
- **Hardware-aligned** with GPU SRAM/HBM architecture.
- **Scales cleanly to long contexts** thanks to `O(N)` memory complexity instead of `O(N^2)`.

---

## Conclusion

Stepping back, each milestone in Attention solved a concrete bottleneck:

- **Additive Attention** broke the RNN seq2seq *information bottleneck*.
- **Self-Attention & Multi-Head Attention** (alongside **Causal** and **Cross-Attention**) formed the parallelizable backbone of the Transformer.
- **Disentangled Attention, GQA, and Sliding Window** refined position handling, KV Cache footprint, and attention span.
- **Flash Attention** tackled GPU memory I/O via **Tiling** and **Recomputation** — preserving exactness while dropping memory to `O(N)`.

Yet pure Self-Attention has one quirk: shuffle the words in a sentence and pure Self-Attention is permutation-equivariant — it has no built-in sense of word order! How do we teach a Transformer which word comes first and stretch context to hundreds of thousands of tokens? That's the story of our next post on [**Positional Encoding**](./2026-12-01-positional-encoding-tu-sinusoidal-rope-den-long-context-va-qwen25-en.md)! Don't forget to check out the hands-on repo below as well.

---

## Read Next

- **Next post:** [Positional Encoding: From Sinusoidal and RoPE to Long Context Scaling and Qwen 2.5](./2026-12-01-positional-encoding-tu-sinusoidal-rope-den-long-context-va-qwen25-en.md) — Teaching Self-Attention word order, scaling Long Context (PI, NTK-aware, YaRN), and assembling a full Qwen 2.5 block.
- **Previous post:** [Tokenization in NLP: From BPE and WordPiece to Unigram](./2026-12-01-tong-quan-tokenization-trong-nlp-en.md) — Turning raw text into numerical Token IDs for LLMs.

---

## References

- [Hands-on Practice Repo: study-pretrain-qwen (GitHub)](https://github.com/XTcode3101/study-pretrain-qwen)
- [FlashAttention: Fast and Memory-Efficient Exact Attention with IO-Awareness (Viblo)](https://viblo.asia/p/llm-101-flashattention-fast-and-memory-efficient-exact-attention-with-io-awareness-yZjJY3jXVOE)
- [DeBERTa: Decoding-enhanced BERT with Disentangled Attention (arXiv)](https://arxiv.org/abs/2006.03654)
- [Large Language Models: DeBERTa with Disentangled Attention (Towards Data Science)](https://towardsdatascience.com/large-language-models-deberta-decoding-enhanced-bert-with-disentangled-attention-90016668db4b/)
