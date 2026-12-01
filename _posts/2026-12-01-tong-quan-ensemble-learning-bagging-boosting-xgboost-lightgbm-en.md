---
title: "Ensemble Learning: From Bagging & Boosting to XGBoost and LightGBM"
description: "An overview of Ensemble Learning from Bagging, AdaBoost, and Gradient Boosting to the system and algorithmic optimizations behind XGBoost and LightGBM (GOSS, EFB)."
date: 2026-12-01 07:30:00 +0700
categories:
  - Machine Learning
  - Ensemble Learning
tags:
  - ensemble-learning
  - bagging
  - boosting
  - xgboost
  - lightgbm
  - machine-learning
pin: false
toc: true
media_subpath: /assets/img/posts/
---

Hello, fellow tech enthusiasts! If you've ever worked with tabular data on Kaggle or in production, you've surely run into names like Random Forest, XGBoost, and LightGBM. Behind their strength is **Ensemble Learning** — the philosophy of combining multiple individual models into a collective strong enough to outperform any single model on its own. Today, let's take a tour from the foundational principles of Bagging and Boosting to the engineering optimizations that made XGBoost and LightGBM famous.

---

## I. Overview of Ensemble Learning

The core idea of Ensemble Learning is intuitive: instead of trying to build one perfect model right away, we build a **family of slightly weaker models** and combine them effectively to obtain a composite model that performs far better.

In practice, Ensemble Learning falls into **three main paradigms**:

- **Bagging (Bootstrap Aggregating)**: builds a large number of models (usually of the same type) on different data subsamples drawn from the training dataset. These models are trained **independently and in parallel**, and their outputs are averaged (or voted on) to produce the final prediction.
- **Boosting**: builds models **sequentially**, where each new model learns to correct the errors made by the previous ones.
- **Stacking**: builds several models (usually of different types) along with a **meta-model** (supervisor model). The base models are trained independently, and the meta-model learns the best way to combine their predictions.

Regardless of the approach, Ensemble Learning shares several key characteristics:

- **Diversity matters more than individual strength**: an ensemble doesn't need every base model to be super strong — it needs the models to **make different errors** (which is why Decision Trees are commonly chosen as base models).
- **Reduces variance better than bias**: especially evident in Bagging.
- **Trades interpretability for accuracy**: a single decision tree is easy to explain, whereas a forest of hundreds of trees is not.
- **Lack of data diversity hurts performance**: if all models see identical data and make identical mistakes, combining them adds little value.
- **More models isn't always better**: you shouldn't keep adding models indefinitely — stop at the **saturation point**.

---

## II. Bagging: The Power of Independent Crowds

With the big picture in mind, let's start with the first paradigm: **Bagging**. Its core idea is simple: train many models on different slices of the data, then average (or take a majority vote over) all of their predictions.

The Bagging workflow has 4 steps:

1. **Step 1**: Generate multiple subsets from the original dataset, each with the same number of samples, by sampling **with replacement** (*bootstrap sampling*).
2. **Step 2**: Train a **base model** on each subset.
3. **Step 3**: Train all models **in parallel**, completely independently of one another.
4. **Step 4**: Combine predictions from all models (e.g., averaging for regression or voting for classification) to form the final output.

The diagram below illustrates the full Bagging lifecycle — splitting the original data into bootstrap subsets, passing each through an independent classifier, and aggregating into an Ensemble Classifier:

![Bagging workflow diagram: Original Data through Bootstrapping and Aggregating into an Ensemble Classifier](ensemble-learning-image17.png)
*Bootstrap sampling creates slightly different subsets, encouraging decision trees to grow in diverse directions.*

Thanks to this design, Bagging has three standout properties:

- **Reduces variance strongly**, while reducing bias very little.
- Models are easy to **train in parallel**.
- **Bootstrap sampling** is the primary source of model diversity.

---

## III. Boosting: Learning from Past Mistakes

Bagging excels at cutting down variance, yet it has a clear limitation: models in Bagging learn completely separately without influencing one another. In some cases, multiple models can end up learning the same patterns or repeating the same mistakes — there is no way to steer how newly added models evolve.

**Boosting** was born to address that exact bottleneck. Instead of running in parallel, Boosting builds a sequence of weak models that **complement one another**: each subsequent model focuses on the cases where earlier models fell short.

### III.1. AdaBoost (Adaptive Boosting)

The classic pioneer of Boosting is **AdaBoost**. Its idea is straightforward: it starts by assigning equal weights to all training samples, then iteratively adjusts those weights so that the next model pays much more attention to misclassified data points.

This mechanism reduces both **bias** and **variance**, making AdaBoost very effective for classification — though the trade-off is high sensitivity to noisy data and **outliers**.

The AdaBoost procedure runs as follows:

- Initialize equal weights for all data points.
- At iteration `i`:
  1. Train model `i` using the current weights `w_i`.
  2. Compute the loss value and derive the **confidence score** `c_i` for model `i`.
  3. Update sample weights: **increase** the weight of misclassified points and **decrease** the weight of correctly classified points.

The illustration below shows how misclassified samples (red X box) receive higher weight when passed to the next classifier:

![AdaBoost illustration: data weights are re-adjusted across iterations based on correct vs. incorrect predictions](ensemble-learning-image4.png)
*Each iteration shifts "attention" toward the harder samples.*

In terms of properties, AdaBoost **reduces bias strongly**, but because it chases misclassified points so aggressively, it is **very sensitive to noise and outliers**.

In practice, the model weight (confidence score) for the `i`-th model is computed as:

![Model weight formula in AdaBoost](ensemble-learning-image19.png)
*Models with lower error earn a stronger voice in the final prediction.*

And here is an example of the sample weight update rule after each iteration:

![Sample weight update formula in AdaBoost](ensemble-learning-image13.png)
*Sample weights scale exponentially based on the confidence of the latest model.*

### III.2. Gradient Boosting

While AdaBoost focuses on reweighting samples for classification, **Gradient Boosting** generalizes the idea: each new model is trained to minimize an **arbitrary loss function**.

Instead of tweaking sample weights, training a new model in Gradient Boosting is equivalent to computing the gradient of the loss function and updating the current ensemble in the direction that lowers the loss — just like performing **gradient descent in function space**.

The three formulas below summarize how Gradient Boosting frames the optimization objective and computes gradients with respect to current predictions:

![Objective function and additive model update in Gradient Boosting](ensemble-learning-image11.png)
*The ensemble prediction is built additively step by step along the loss-descent direction.*

![Loss function gradient with respect to predicted values](ensemble-learning-image16.png)
*The gradient acts as a compass showing the next tree what to learn.*

![Pseudo-residual representation as the negative gradient of the loss function](ensemble-learning-image10.png)
*Pseudo-residuals capture the remaining error that the next model needs to compensate for.*

The steps of Gradient Boosting are clean and consistent:

- Initialize a base model `F_0` fit to the dataset.
- At iteration `i`:
  1. Compute new **pseudo-residuals** by evaluating the loss gradient for each sample.
  2. Train a new model to fit those pseudo-residuals.
  3. Update the overall model by adding the new model's contribution.

The diagram below visualizes this chain of trees: each new tree learns directly from the residuals (`r_1`, `r_2`, ...) left behind by the previous ones:

![Gradient Boosted Trees diagram: Tree 1 produces residuals r1 for Tree 2, continuing up to Tree N](ensemble-learning-image6.png)
*Each new tree doesn't learn from scratch — it fits the remaining error of the ensemble so far.*

Key characteristics of Gradient Boosting include:

- Typically uses a **learning rate** so the model learns gradually, stays stable, and avoids overfitting:

![Gradient Boosting update formula with learning rate](ensemble-learning-image21.png)
*The learning rate shrinks each tree's step size for smoother convergence.*

- **Sequential training** — trees cannot be trained in parallel directly.
- Still **sensitive to noise**.
- Final prediction is the **cumulative sum** across all trees.

In practice, to optimize the update step, Gradient Boosting also uses a **gamma** parameter (Newton step) and **pseudo-Newton residuals**:

![Gamma parameter (Newton step) formula in Gradient Boosting](ensemble-learning-image7.png)
*The gamma step optimizes the contribution magnitude of each leaf region.*

![Pseudo-Newton residuals formula in Gradient Boosting](ensemble-learning-image1.png)
*Second-order information yields more accurate residual estimates.*

---

## IV. XGBoost: Gradient Boosting Tuned Down to the Bit

Building on Gradient Boosting, the ML community made a major leap forward with **XGBoost** (*eXtreme Gradient Boosting*). It is a boosting-family algorithm widely used for both regression and classification, renowned for three things: **high accuracy, high speed, and stability**.

### IV.1. Regularized and Gradient Tree Boosting

To prevent overfitting, XGBoost applies **Shrinkage** (learning rate) and **Column Subsampling** (sampling only a subset of feature columns per split). More importantly, it adds a **regularization term** directly into the objective function to control tree complexity:

![XGBoost objective function with regularization term](ensemble-learning-image12.png)
*XGBoost's objective balances prediction error against tree complexity (number of leaves and leaf weights).*

Applying a second-order Taylor expansion transforms the Gradient Tree Boosting objective into:

![Second-order Taylor expansion of the XGBoost objective](ensemble-learning-image2.png)
*Using both first-order (gradient) and second-order (hessian) terms makes tree optimization faster and more general.*

Solving this equation for the optimal leaf weights gives a closed-form solution:

![Optimal leaf weight and minimum objective value in XGBoost](ensemble-learning-image3.png)
*Optimal leaf weights are computed directly from the sum of gradients and hessians.*

And to decide whether splitting a node into two child leaves is worthwhile, XGBoost evaluates **Gain**:

![Split Gain formula in XGBoost](ensemble-learning-image20.png)
*A split is only accepted if its Gain exceeds the regularization threshold gamma.*

### IV.2. XGBoost's Split-Finding Algorithm

On large datasets, scanning every possible split threshold for every feature is expensive. XGBoost solves this by grouping feature values into **buckets/bins**, summing Gradients and Hessians inside each bucket, and finding the best split across bucket boundaries.

![Weighted quantile sketch and bucketed Gradient/Hessian aggregation for split finding](ensemble-learning-image8.png)
*Weighted Quantile Sketch picks candidate split points smartly based on data distribution.*

A subtle detail here is that candidate split points are **ranked using the Hessian** — meaning regions with higher uncertainty (larger Hessian) get finer-grained buckets.

### IV.3. Sparsity-aware Split Finding

Real-world datasets frequently contain missing values or sparse features. Rather than forcing users to impute everything manually, XGBoost learns the optimal path for missing data automatically: at each split, it tries sending all missing values to the **left branch** and then to the **right branch**, picking whichever yields the higher **Gain** as the **default direction**.

![XGBoost Sparsity-aware Split Finding algorithm testing left/right default directions for missing values](ensemble-learning-image5.png)
*XGBoost turns missing-value handling into a natural part of split finding.*

### IV.4. Column Block, Cache-aware Access, and Out-of-core Computation

Beyond the math, XGBoost is a masterpiece of systems engineering:

- **Column Block for Parallel Learning**: XGBoost pre-sorts feature columns along with their sample indices and stores them in RAM as **Column Blocks**. Because data is already sorted by column, split finding can run in parallel across CPU threads.

![Column Block structure storing sorted feature columns with indices for parallel processing](ensemble-learning-image18.png)
*Column Blocks eliminate the need to re-sort data at every tree level.*

- **Cache-aware Access**: accessing gradients by non-contiguous indices causes frequent CPU cache misses. XGBoost solves this by giving each thread a small internal buffer to prefetch gradient values, dramatically speeding up lookups.
- **Blocks for Out-of-core Computation**: when a dataset exceeds RAM capacity, instead of letting the CPU sit idle waiting for slow disk reads, XGBoost uses a smart threading pipeline:
  - **Block Partitioning**: the dataset is split and stored on disk as discrete Blocks.
  - **Independent Prefetch Thread**: while CPU cores compute on Blocks currently in RAM, a background thread prefetches upcoming Blocks from disk.
  - **Pipelined Execution**: by the time the CPU finishes one Block, the next is already waiting in RAM, hiding disk latency and keeping the CPU busy.
  - **Block Compression**: data on disk is compressed column-wise (*Columnar Compression*) and decompressed **on the fly** while loading into RAM — trading a tiny bit of CPU to slash disk I/O, the main bottleneck.
  - **Disk Sharding**: if multiple disks are available, XGBoost reads in parallel across them to multiply read bandwidth and keep the CPU fed.

---

## V. LightGBM: Lighter and Faster for Massive Data

XGBoost is already fast, but when datasets grow to tens of millions of rows and thousands of features, training time can still become a bottleneck. **LightGBM** (*Light Gradient Boosting Machine*), developed by **Microsoft**, was built specifically to tackle two pain points of traditional GBDT: **large sample counts** and **high feature dimensionality**.

### V.1. Gradient-based One-Side Sampling (GOSS)

In traditional GBDT, computing Information Gain over the entire dataset at every node is extremely expensive when the sample count (`N`) is huge. **GOSS** solves this by **reducing the number of samples** while keeping the "most informative" ones for tree construction.

**Core principle**: GOSS builds on the observation that samples with **large Gradients** contribute far more to Information Gain:

- **Large Gradient**: samples with high error that the model needs to prioritize learning from.
- **Small Gradient**: samples already well-learned (low error) that contribute little to changing tree structure.

**GOSS workflow** (instead of discarding small-gradient samples outright, which would distort the data distribution):

1. **Sort**: sort all samples in descending order by the absolute value of their Gradient.
2. **Keep the "Top" group (`a`)**: retain the top `a` fraction of samples with the largest Gradients (set `A`).
3. **Sample the "Bottom" group (`b`)**: randomly sample a subset `B` from the remaining (small-gradient) samples.
4. **Weight Scaling**: to compensate for downsampling the small-gradient group, GOSS multiplies the Gradients of samples in `B` by `(1 - a) / b`. This brings the total weight back close to the original dataset size, preserving unbiased Information Gain estimates.

The full GOSS algorithm is summarized in the pseudocode below:

![Pseudocode of GOSS (Gradient-based One-Side Sampling) in LightGBM](ensemble-learning-image9.png)
*GOSS keeps all high-error samples and weight-scales a random subset of the rest.*

### V.2. Exclusive Feature Bundling (EFB)

While GOSS handles the "vertical" scale (number of rows), **EFB** (*Exclusive Feature Bundling*) tackles the "horizontal" scale — the *curse of dimensionality* when features are numerous and **sparse**.

In real-world datasets (especially after One-Hot Encoding), data is often very sparse: many features never take non-zero values at the same time. EFB exploits this property to compress feature dimensionality with virtually no loss of information.

**Core principle**: in a sparse feature space, many feature pairs are **mutually exclusive**: when feature A is non-zero, feature B is zero, and vice versa. EFB bundles these mutually exclusive features into a single feature (a **Bundle**), cutting down the number of dimensions to scan.

**Step 1 — Greedy Bundling**:

- Build a graph where each vertex represents a feature.
- Add edges between features that conflict (are simultaneously non-zero on samples).
- Use a **Greedy** algorithm to group features with the fewest conflicts into shared bundles.

![Pseudocode of Greedy Bundling and Merge Exclusive Features in LightGBM](ensemble-learning-image15.png)
*Greedy Bundling (left) groups low-conflict features into bundles.*

**Step 2 — Merge Exclusive Features**:

To merge features in a bundle while letting the model still distinguish them, EFB adds an **offset** to each feature's original values.

For example, suppose Feature A takes values in `[0, 10]` and Feature B takes values in `[0, 20]`. To merge A and B, we keep A as-is and add `10` to B's values. The resulting Bundle spans `[0, 30]` — when the model scans this range, it can still tell A's thresholds apart from B's.

![Pseudocode of Merge Exclusive Features using offsets to combine multiple features into one](ensemble-learning-image15.png)
*Merge Exclusive Features (right) applies bin-range offsets to preserve boundaries between bundled features.*

---

## Conclusion

Tracing the evolution from the earliest Ensemble Learning ideas to modern algorithms reveals a clear progression:

- **Bagging** shows the power of independent diversity to drive down **variance**.
- **Boosting** (AdaBoost, Gradient Boosting) demonstrates sequential error-correction to cut **bias** and optimize arbitrary loss functions.
- **XGBoost** brings Gradient Boosting to industrial scale with regularization, second-order optimization, smart missing-value handling, and hardware-aware engineering from CPU cache to disk.
- **LightGBM** pushes massive-data limits even further via **GOSS** (smart sample reduction) and **EFB** (sparse feature compression).

If you're working with tabular data, understanding these building blocks will give you a solid foundation for choosing models and tuning hyperparameters rather than guessing blindly. Check out the practice repo below to experiment with the code yourself!

---

## References

- [Hands-on Practice Repo: study-ensemble-learning (GitHub)](https://github.com/XTcode3101/study-ensemble-learning)
