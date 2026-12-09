---
layout: post
title: A Shortcut for Diffusion Language Models
date: 2026-12-09
related_posts: false
_styles: >
  .post-content h3 {
    font-size: 1.25rem;
    font-weight: 600;
    margin-top: 2.25rem;
    margin-bottom: 0.6rem;
  }
lang: en
ref: shortcut-dlm
description:
tags:
categories:
---

### Intro
One clear path forward for Diffusion Language Models (DLMs) is to simplify them into causal attention models capable of multi-token output while dropping bidirectional attention. Put simply, it is **an LLM with native Multi-Token Prediction (MTP)**. We refer to it below as the Causal Diffusion Language Model (Causal DLM). This generative paradigm inherits the mature capabilities and inference infrastructure of modern autoregressive (AR) models while bringing in the parallel decoding speedups of diffusion, making it, in both theory and current practice, a serious challenger to standard autoregression.

<img src="/assets/img/blog/shortcut-dlm/ar_bidlm_cdlm_comparison.png" alt="Figure 1" class="img-fluid" style="display: block; margin: 0 auto; width: 100%; max-width: 420px; height: auto;">

<div class="caption" style="text-align: center; font-size: 0.875em; opacity: 0.7;">Figure 1: Causal DLM emerges as a hybrid of two paradigms.</div>

### The Tricky Problems
The biggest selling point of diffusion language models today is parallel decoding, that is, predicting multiple token positions in a single forward pass, which promises a breakthrough in decoding speed, at least in theory. In practice, however, surging compute costs and the lack of mature inference engines mean that, at larger batch sizes, DLMs actually run slower than autoregressive models. DLMs also suffer from other practical issues. For instance, they are noticeably sensitive to numerical precision, and inference quality can vary significantly across precisions. A higher theoretical ceiling comes at the cost of tricky problems in training and serving infrastructure.

### The Downside of Sticking to Theory
A stubborn obstacle for DLMs is that they cannot plug directly into the battle tested infrastructure built for autoregressive models. Two things stand in the way: **Any Order Decoding** and **Bidirectional Attention**. If both components make infrastructure adaptation painful, and stripping them out still preserves parallel decoding, why should we carry these extra burdens? In fact, *The Flexibility Trap* [1] and *WeDLM* [2] each argue that (1) arbitrary order decoding and (2) bidirectional attention either have inherent limitations or are simply unnecessary. For language reasoning in particular, both features may actually do more harm than good. Strip them away, and a diffusion language model reduces to a model performing contiguous parallel decoding under causal attention (retaining its acceleration advantage), which is a **Causal DLM**. That might not sit well with diffusion purists. Still, shedding the theoretical baggage buys a lot in return. For example, adapting a pretrained AR model into a Causal DLM is substantially easier than adapting it to bidirectional attention.

### Native MTP (Multi-Token Prediction)
A Causal DLM is native MTP. The final layer hidden states of a Transformer contain far more than just the identity of the immediate next token; they also carry predictive information about upcoming text further ahead. Yet the next token prediction paradigm forces the model to emit only a single token per step, underutilizing what is already encoded in those hidden states. DeepSeek's MTP predicts future tokens by attaching auxiliary heads. The potential advantage of a Causal DLM is that it needs no extra heads at all. By feeding multiple absorbing state noise tokens directly as input (in plain terms: passing in multiple `[MASK]` tokens), the model predicts the tokens at all of those positions through its own original output head (see Figure 1). Every predicted token stands on more equal footing, decoded through the exact same head. Better yet, how many tokens are predicted in a single forward pass is dynamically controlled by how many `[MASK]` tokens you append. It is no longer capped by a preconfigured number of auxiliary heads.

### A Different Training Objective
In DeepSeek's MTP, as the main model reads the current token to predict the next one, auxiliary modules dig further into its hidden states to extract what the second or third upcoming token will be. Because the autoregressive model itself remains focused on learning the immediate next token (with the MTP loss playing a largely auxiliary role), the information about further ahead tokens stored in its hidden states stays quite limited. By contrast, a Causal DLM enjoys a much more flexible loss formulation. It can directly treat **"predicting multiple future tokens"** as the primary training objective, giving parallel prediction a higher theoretical ceiling. Of course, whether absorbing state noise like `[MASK]` interferes with representations in the embedding space, and whether multi-token training degrades first token accuracy, still need more experiments before a convincing answer emerges. **Whether multi-token prediction capability scales up with model size** is another high value open question.

### The Advantage in Reinforcement Learning (RL)
When MTP models built on auxiliary prediction heads undergo RL training, optimization still primarily targets the next token, while extra auxiliary losses are needed to keep the auxiliary heads aligned with a constantly shifting main model. The advantage of a Causal DLM, by contrast, is that **it can directly optimize the parallel decoding policy itself, rather than just next token prediction.** [Technical version] If we require the model to generate via contiguous parallel decoding (decoding a contiguous span of tokens per forward pass without skipping over unresolved `[MASK]` tokens, essentially keeping KV states fixed and consistent across forward passes), we can append an equal length `[MASK]` suffix after the rollout sequence and construct a trajectory aware attention mask to compute the exact conditional token generation probabilities of the entire rollout in a single forward pass. [Plain English version] Put simply, the exact likelihood of the model's rollout policy can be computed in one forward pass (see Figure 2) with no approximations required, so we can directly reuse standard AR reinforcement learning frameworks out of the box.

<img src="/assets/img/blog/shortcut-dlm/cdlm_rl.png" alt="Figure 2" class="img-fluid" style="display: block; margin: 0 auto; width: 100%; max-width: 760px; height: auto;">

<div class="caption" style="text-align: center; font-size: 0.875em; opacity: 0.7;">Figure 2: Exact likelihood computation for the rollout policy.</div>

### Reasoning and Diffusion (A Conjecture)
"Reasoning" in language models is really hard to explain clearly. The prevailing view is that LLM reasoning works by guiding the model to imitate human thought processes in text, ultimately boosting answer accuracy (trading generation length for output accuracy). Yet that purely outcome driven view misses part of the picture. The fact that imitating human reasoning traces improves answer quality strongly suggests that reasoning text as training data possesses distinctive structural properties. Code, for example, is heavily structured, and models learn that structure remarkably well. Arbitrary order decoding grants a model greater degrees of freedom at inference time, but it also shatters the explicit left-to-right structure embedded inside reasoning traces. A Causal DLM preserves that left-to-right textual progression while still emitting tokens in parallel. It is perhaps closer to how humans actually think. After all, we rarely think one word at a time, nor do we jump around filling in words out of order.

### Afterword
Calling Causal DLM a "shortcut" reflects the sweet spot this paradigm occupies (a bit of playing both sides, admittedly): it enjoys the mature infrastructure of AR models while inheriting the parallelism of diffusion. Causal DLM has the makings of the next paradigm, with native MTP support, friendly infrastructure, and considerable scaling potential. Even so, diffusion language models still have a long road ahead, since their autoregressive rival is simply too strong. We are waiting for the next inflection point for diffusion language models.

— Written on December 8, 2026

### References
[1] Zanlin Ni et al. *The Flexibility Trap: Rethinking the Value of Arbitrary Order in Diffusion Language Models*. ICML 2026 (Outstanding Paper), arXiv:2601.15165.  
[2] Aiwei Liu et al. *WeDLM: Reconciling Diffusion Language Models with Standard Causal Attention for Fast Inference*. ICML 2026 (Oral), arXiv:2512.22737.  
[3] Qi He et al. *cd1: Reinforcing Causal Diffusion Language Models with Exact Likelihood Policy Optimization over Contiguous Parallel Decoding*. arXiv:2612.11346, 2026.  
[4] Anastasios Gerontopoulos et al. *Multi-Token Prediction Needs Registers*. NeurIPS 2025, arXiv:2505.10518.  
[5] Mohammad Samragh et al. *Your LLM Knows the Future: Uncovering Its Multi-Token Prediction Potential*. arXiv:2507.11851, 2025.
