---
title: "Positional Encoding: From Sinusoidal and RoPE to Long Context Scaling and Qwen 2.5"
description: "Exploring Positional Encoding in Transformers: Sinusoidal, Learned, RoPE, context extension methods (PI, NTK-aware, YaRN), and how everything fits together in Qwen 2.5."
date: 2026-12-01 07:37:00 +0700
categories:
  - AI & Agent
  - LLM
tags:
  - positional-encoding
  - rope
  - long-context
  - yarn
  - qwen
  - transformer
pin: false
toc: true
---

Hello, fellow tech enthusiasts! In our first two posts, we explored [**Tokenization**](./2026-12-01-tong-quan-tokenization-trong-nlp-en.md) (splitting text into numerical IDs) and [**Attention**](./2026-12-01-attention-la-gi-en.md) (allowing tokens to communicate in parallel). Yet pure Self-Attention has a curious blind spot: if you swap *"The cat chased the mouse"* into *"The mouse chased the cat"*, raw dot-product attention has no intrinsic notion of which word came first! Giving a Transformer a sense of sequence order requires **Positional Encoding**. Today, let's trace the journey from **Sinusoidal** and **Learned Embeddings** to **RoPE**, long-context extension techniques (**PI**, **NTK-aware**, **YaRN**), and finally see how every piece snaps together inside **Qwen 2.5**.

---

## I. Foundational Positional Encoding Methods

### 1. Sinusoidal Positional Encoding

In the original 2017 Transformer paper, the authors introduced **Sinusoidal Positional Encoding** — encoding token positions purely through deterministic trigonometric functions with zero learnable parameters.

Each position `pos` is mapped to a vector of sine and cosine waves oscillating at geometric frequencies across embedding dimensions `k`:

![Sinusoidal Positional Encoding formula using sine on even dimensions and cosine on odd dimensions](../assets/img/posts/pos-sinusoidal-formula.png)
*Even dimensions use sine and odd dimensions use cosine with geometrically increasing wavelengths.*

The variables in the formula denote position index, dimension index, and embedding size `d_model`:

![Definitions of pos, i, and d_model in Sinusoidal Positional Encoding](../assets/img/posts/pos-sinusoidal-vars.png)
*Each position pos gets a positional vector matching the word embedding dimension d_model.*

Because wavelength varies across dimensions:
- **Low dimensions** oscillate rapidly → sensitive to **nearby** positions.
- **High dimensions** oscillate slowly → capture **long-range** relationships.

As a result, every position receives a unique **"wave signature"**. Instead of concatenating (which would widen hidden dimensions), the Positional Encoding vector is **added directly** to the Word Embedding:

![Adding Positional Encoding directly to Word Embedding](../assets/img/posts/pos-add-embedding.png)
*Semantic meaning and positional identity merge right at the Transformer input.*

Sine and cosine were chosen for three compelling reasons:

- Values stay bounded within `[-1, 1]`, keeping training stable with **no extra learnable parameters**.
- Thanks to trigonometric angle-addition identities, `PE(pos + k)` is a linear function of `PE(pos)`, making **relative position relationships** easy to learn.
- Turning discrete positions into a smooth continuous wave space helps models extrapolate in principle to sequences longer than those seen in training.

### 2. Learned Positional Embeddings

Another common approach — adopted by **BERT** and **GPT-2** — is **Learned Positional Embeddings**: treat each position index like a vocabulary entry with its own learnable embedding vector optimized end-to-end via backpropagation.

Like Sinusoidal encoding, learned position vectors are added directly to word embeddings. They work well when sequence length stays fixed within training bounds, but **fail to generalize** past the maximum training length and are harder to interpret.

*(Beyond these two additive methods, architectures like DeBERTa keep content embeddings clean and inject relative position separately inside **Disentangled Attention** — covered in detail in [What Is Attention?](./2026-12-01-attention-la-gi-en.md).)*

---

## II. RoPE (Rotary Position Embedding)

Both Sinusoidal and Learned Positional Embeddings add absolute position information at the input layer. In natural language, however, what usually matters most is **relative distance** between two tokens (how far *"cat"* is from *"mouse"*), rather than whether *"cat"* sits at index 5 or index 500.

**RoPE (Rotary Positional Embedding)** takes a fundamentally different route: instead of adding position vectors, RoPE **rotates** the **Query (`Q`)** and **Key (`K`)** vectors in 2D subspaces by angles proportional to token position!

Its mathematical goal is captured in the identity below: the inner product between `Q` at position `m` and `K` at position `n` depends solely on token contents `x_m, x_n` and their **relative distance `(m - n)`**:

![Core RoPE identity where inner product depends only on relative distance m - n](../assets/img/posts/pos-rope-relative-property.png)
*RoPE turns dot-product attention into an explicit function of relative distance.*

Consider a simple intuition: suppose `"Cat"` ("Mèo") appears at position `m` and `"Mouse"` ("Chuột") appears at position `n`:

![Example rotating Query at position m by m*theta and Key at position n by n*theta](../assets/img/posts/pos-rope-cat-mouse-example.png)
*Each token position corresponds to a proportional rotation angle on the 2D plane.*

Why does rotation yield relative distance automatically? The secret lies in **complex numbers and Euler's rotation formula**:

![Complex numbers, polar representation, and Euler's rotation formula](../assets/img/posts/pos-rope-complex-rotation.png)
*In the complex plane, rotating a vector by angle θ corresponds to multiplying by e^(iθ).*

When vectors are expressed in complex form and we take the real part of their inner product, Query's angle (`mθ`) and Key's angle (`nθ`) subtract cleanly into `(m - n)θ`:

![Complex inner product showing angles canceling into relative difference (m - n)theta_0](../assets/img/posts/pos-rope-dot-product-complex.png)
*The relative angle (m - n)θ_0 emerges naturally without extra bias matrices.*

In practice, RoPE partitions a `d`-dimensional vector into consecutive **2D pairs** `(x_1, x_2), (x_3, x_4), ...` Each pair is treated as a 2D point rotated by a **2×2 rotation matrix**:

![General 2D rotation matrix rotating coordinates (x, y) by angle theta](../assets/img/posts/pos-rope-2d-matrix.png)
*Orthogonal 2D rotation preserves the norm of the embedding vector.*

Applied to Query pair `(q_1, q_2)` at position `m`, the concrete transformation is:

![2D rotation matrix applied to Query pair (q_1, q_2) at position m with angle m*theta](../assets/img/posts/pos-rope-q-rotation-matrix.png)
*Query coordinates at position m are rotated by mθ prior to the dot product with Key.*

This elegant design gives RoPE a compelling set of strengths that made it standard across nearly every modern LLM (**Llama, GPT, Claude, Mistral, Gemini, Qwen...**):

- **Automatically encodes relative position** via `(i - j)` rather than absolute indices `i, j`.
- **Preserves vector geometry and norm** (orthogonal transformation without distorting content embeddings).
- **Simple, fast to compute**, and **scales well** to long contexts.

---

## III. Handling Long Context with RoPE

Although RoPE generalizes better than absolute embeddings, pushing *inference* length far beyond the training window (e.g., trained at 4K tokens, evaluated at 32K or 128K) still causes degradation:

- Rotation angles grow far outside the range seen during training.
- **Phase aliasing** emerges across periodic components.
- Long-distance attention becomes noisy, hurting *retrieval* and *long-range reasoning*.

To stretch RoPE's context window without pretraining from scratch, three major scaling methods emerged.

### 1. Linear Position Interpolation (PI)

**Position Interpolation (PI)** takes a direct approach: linearly downscale long inference positions back into the position range the model already learned during training. For example, if trained with `L_train = 4096` and evaluated at `L_test = 32768`, position `p` maps to `p'` by `L_train / L_test`:

![Position Interpolation formula p' = p * (L_train / L_test)](../assets/img/posts/pos-pi-formula.png)
*PI compresses long-sequence angles back inside RoPE's familiar training range.*

- **Pros**: simple, extends context effectively, and works with minimal (or even zero) retraining.
- **Cons**: uniform compression crowds adjacent positions together, reducing *local resolution*, making neighboring tokens harder to distinguish, and **degrading short-context quality**.

### 2. NTK-aware Scaling

To avoid crushing local resolution, **NTK-aware Scaling** (grounded in Neural Tangent Kernel theory for RoPE Transformers) inspects RoPE's per-dimension angular frequency:

![RoPE angular frequency formula theta_i = base^(-2i/d)](../assets/img/posts/pos-ntk-freq-formula.png)
*Small dimension indices i correspond to high frequencies (local relations), while large i correspond to low frequencies (long-range relations).*

NTK-aware Scaling **increases the `base`** rather than scaling positions uniformly: high-frequency dimensions preserve local structure better, while low-frequency dimensions slow down enough to accommodate longer spans.

- **Pros**: preserves **short-context quality better** than PI and extrapolates more smoothly.
- **Cons**: trickier to tune and still experiences degradation at extreme context lengths.

### 3. YaRN (Yet another RoPE extensioN)

**YaRN** refines both PI and NTK-aware Scaling: **instead of scaling all frequencies equally**, it applies band-specific scaling across frequency ranges to balance *local* and *long-range* attention:

- **Low-frequency components** → scaled more aggressively to support *long context*.
- **High-frequency components** → scaled minimally (or left untouched) to preserve *local structure*.

YaRN defines a smooth interpolation factor `γ(r(i))` over normalized frequency index `r(i)`:

![YaRN frequency-band interpolation formula using gamma(r(i))](../assets/img/posts/pos-yarn-main-formula.png)
*Factor γ smoothly blends between unscaled frequencies and scale factor 1/s.*

In the **high-frequency** regime (local dependencies), `γ = 0`, leaving frequencies untouched:

![YaRN high-frequency regime where gamma = 0 keeps theta_i unchanged](../assets/img/posts/pos-yarn-high-freq.png)
*High frequencies remain intact so fine-grained local syntax stays sharp.*

In the **low-frequency** regime (long-range dependencies), `γ = 1`, scaling frequencies down by `s`:

![YaRN low-frequency regime where gamma = 1 divides frequency by s](../assets/img/posts/pos-yarn-low-freq.png)
*Low frequencies stretch their wavelength to cover long contexts without phase wrapping.*

Between thresholds `α` and `β`, a linear ramp function transitions smoothly:

![Linear ramp function transitioning between thresholds alpha and beta in YaRN](../assets/img/posts/pos-yarn-ramp-vars.png)
*Ramp function γ(r) bridges high- and low-frequency bands cleanly.*

- **Pros**: more stable than PI, minimal *short-context* loss, and strong scaling to very long contexts (`32k`, `128k`, and beyond).
- **Cons**: slightly more complex implementation and typically benefits from brief continued fine-tuning.

---

## IV. Completing the Puzzle Inside Qwen 2.5

Now that we understand Tokenization, Attention (GQA), and Positional Encoding (RoPE), let's see how these components come together in a flagship open-weights LLM like **Qwen 2.5**. Alongside RoPE and GQA, Qwen 2.5 adopts two crucial upgrades in normalization and feed-forward layers.

### 1. RMSNorm (Pre-norm)

The original 2017 Transformer used **LayerNorm**, which computes both the mean (`μ`) and variance (`σ²`) plus a learnable bias (`b_i`):

![Original LayerNorm formula requiring mean, variance, and bias](../assets/img/posts/pos-layernorm-formula.png)
*Classic LayerNorm incurs extra reductions for mean subtraction and bias addition.*

**RMSNorm** (*Root Mean Square Layer Normalization*) drops mean centering and bias altogether, since downstream linear layers in deep networks can absorb offsets naturally:

![RMSNorm formula omitting mean and bias for fewer FLOPs and simpler GPU kernels](../assets/img/posts/pos-rmsnorm-formula.png)
*RMSNorm normalizes purely by the root mean square of activations.*

This makes training and inference faster, reduces memory traffic, and simplifies **GPU kernel fusion**. Placing RMSNorm **before** Attention and MLP (**pre-norm**) also stabilizes gradient flow in deep Transformers.

### 2. SwiGLU Activation

In the Feed-Forward Network (**FFN / MLP**), classic Transformers pass activations through two linear layers separated by a single nonlinearity (ReLU or GELU):

![Classic Transformer FFN architecture with two linear projections](../assets/img/posts/pos-ffn-classic-1.png)
*Traditional FFN routes activations through a single activation pathway.*

![Detailed equation of a classic Transformer FFN](../assets/img/posts/pos-ffn-classic-2.png)
*All hidden channels share one un-gated transformation.*

Modern LLMs like Qwen 2.5 replace this with **SwiGLU**, splitting computation into **two parallel branches**: a value branch (`W_a`) and a **SiLU (Swish)** gating branch (`W_b`), combined via element-wise multiplication:

![SwiGLU formula splitting into value branch W_a and SiLU gate branch W_b](../assets/img/posts/pos-swiglu-1.png)
*Gating lets the network dynamically modulate which features pass through.*

Finally, the gated product projects back down to hidden size via `W_c`:

![Full SwiGLU MLP block equation with output projection W_c](../assets/img/posts/pos-swiglu-2.png)
*SwiGLU consistently improves training convergence and downstream quality over ReLU/GELU FFNs.*

### 3. End-to-End Qwen 2.5 Transformer Block

Bringing together everything from all three posts, a single Transformer block inside **Qwen 2.5** follows this clean pipeline:

1. **Input** (Token IDs from BPE Tokenizer mapped to embeddings)
2. **RMSNorm** (*pre-norm*)
3. **Self-Attention**:
   - `Q, K, V` projections
   - **RoPE** applied directly to `Q` and `K`
   - **GQA (Grouped Query Attention)**
4. **Residual connection**: `x = x + attention_out`
5. **RMSNorm**
6. **FFN / MLP**: powered by **SwiGLU** activation
7. **Residual connection**: `x = x + mlp_out`

---

## Conclusion

That wraps up our 3-part tour under the hood of modern LLMs:

- From **Tokenization** (BPE, WordPiece, Unigram) turning raw text into compact token sequences.
- Through **Attention** (Self-Attention, MHA, Causal, GQA, Flash Attention) connecting context and optimizing GPU memory I/O.
- To **Positional Encoding** (Sinusoidal, RoPE, PI/NTK/YaRN) plus **RMSNorm** and **SwiGLU** forming a complete **Qwen 2.5** block.

Theory sticks best when you build and run every component yourself. All hands-on code for the entire 3-part series is available in the practice repo below — clone it, experiment, and share your thoughts!

---

## More in This Series

- **Part 1:** [Tokenization in NLP: From BPE and WordPiece to Unigram](./2026-12-01-tong-quan-tokenization-trong-nlp-en.md) — Turning raw text into Token IDs with BPE, WordPiece, and Unigram.
- **Part 2:** [What Is Attention?](./2026-12-01-attention-la-gi-en.md) — From Additive and Self-Attention to GQA and GPU-aware Flash Attention.

---

## References

- [Hands-on Practice Repo: study-pretrain-qwen (GitHub)](https://github.com/XTcode3101/study-pretrain-qwen)
- [RoFormer: Enhanced Transformer with Rotary Position Embedding (arXiv)](https://arxiv.org/pdf/2104.09864)
- [Rotary Position Embedding (RoPE) — Tightening Positional Relationships in Transformers (Viblo)](https://viblo.asia/p/rotary-position-embedding-rope-soi-day-that-chat-moi-lien-he-ve-mat-vi-tri-trong-mo-hinh-transformer-m2vJPNBMVeK)
- [Understanding Sinusoidal Positional Encoding in Transformers (Medium)](https://medium.com/@pranay.janupalli/understanding-sinusoidal-positional-encoding-in-transformers-26c4c161b7cc)
- [Transformer Architecture: The Positional Encoding (Kazemnejad)](https://kazemnejad.com/blog/transformer_architecture_positional_encoding/)
- [Visualizing Sinusoidal Positional Encoding (mfaizan)](https://mfaizan.github.io/2023/04/02/sines.html)
- [NTK-Aware Scaling for Context Extension (mbrenndoerfer)](https://mbrenndoerfer.com/writing/ntk-aware-scaling-context-extension)
