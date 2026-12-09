---
layout: post
title: 扩散语言模型的捷径
date: 2026-12-09
related_posts: false
_styles: >
  .post-content h3 {
    font-size: 1.25rem;
    font-weight: 600;
    margin-top: 2.25rem;
    margin-bottom: 0.6rem;
  }
lang: zh
ref: shortcut-dlm
description:
tags:
categories:
---

  
### 导言
Diffusion Language Model（DLM）目前一条可见的路径是简化为支持多 token 输出的因果注意力模型（不再使用双向注意力）。简单讲，是**原生支持 Multi-Token Prediction (MTP) 的LLM**。后文称为因果扩散语言模型（Causal DLM）。这个生成范式既能使用当前成熟的自回归模型能力与推理基建，又能引入并行解码的优势，从理论和现有的实践上可以挑战自回归范式。  
  
<img src="/assets/img/blog/shortcut-dlm/ar_bidlm_cdlm_comparison.png" alt="图一" class="img-fluid" style="display: block; margin: 0 auto; width: 100%; max-width: 420px; height: auto;">

<div class="caption" style="text-align: center; font-size: 0.875em; opacity: 0.7;">图一： Causal DLM 来自于两种范式的混合</div>
  
### 棘手的问题
扩散语言模型当前最大的卖点是能够并行解码（在一次前向过程预测多个位置），实现解码速度上的突破（理论）。但是实际上因为计算量的激增和推理引擎的优化缺位导致在 batch size 较大的情况下速度上不如自回归模型。同时扩散语言模型还存在其他问题，例如受精度影响明显，不同精度下的推理效果差异较大。 理论上更高的上限带来的是训练和推理基建上的难题。  
  
### 坚持理论的弊端
DLM 目前很难解决的问题是无法直接适配到自回归模型已经非常成熟的Infra上。核心原因有两个：任意顺序解码（Any-Order Decoding）和双向注意力（Bidirectional Attention）。既然这两个组件会带来难以适配的问题，同时去掉后还能保持并行解码的功能，为什么我们需要带着这两个组件负重前行。实际上 The Flexibility Trap 和 WeDLM 各自论述（1）任意顺序解码和（2）双向注意力存在局限或者并不必要。在语言推理这个领域下，这两个功能产生的可能是负面影响。如果去掉之后，扩散语言模型会变成一个因果注意力下连续并行解码（保持加速能力）的模型，一个 Causal DLM。这对于坚持扩散理论的研究者不太友好。不过去掉理论的负担之后，也会得到很多，比如从 AR 模型 adapt 到 Causal DLM 的难度相比于 Bidirectional Attention 会降低很多。  
  
### 原生 MTP（Multi-Token Prediction）
Causal DLM 是原生的 MTP。Transformer 模型最后一层输出的 hidden state 当中所包含的信息不止是下一个 token 是什么，实际上也包含了对于后续文本的预测。然而基于 next-token prediction 的范式导致每一次只能输出一个 token，是对于 hidden state 信息的不充分使用。DeepSeek 的 MTP 通过外置辅助 head 实现对于后续 token 的预测。因果扩散模型的优势是不需要额外的 head。直接通过传入多个吸收态的噪声 token （人话：输入是多个 [MASK] token)，让模型在本身的 output head 上就能预测在这些位置上的 token（参照图一）。每一个输出的 token 地位更加平等，都是通过一个 head 进行预测。此外在一次前向过程中预测多少 token 可以通过传入的 [MASK] token 的数量决定，不再被预先设定的 head 数量约束。  
  
### 不一样的训练目标
DeepSeek 的 MTP，是在主模型读入当前 token、预测下一个 token 时，从它的 hidden state 里进一步挖出再往后第二个、第三个 token 是什么。然而自回归模型本身始终聚焦于学习下一个 token 是什么（MTP Loss 偏向辅助），所以在 hidden state 里关于后续 token 的信息是很有限的。相比之下，Causal DLM 的损失函数设计更灵活，可以直接把 **"预测后续多个 token"当作训练目标**，理论上并行预测的潜力更大。至于 [MASK] 这种吸收态噪声会不会干扰 embedding，以及多 token 预测的训练会不会拉低首个位置预测的准确率，还需要更多实验才能得出令人信服的结论。此外，**多 token 预测的能力是否会随着参数量的增加被 scaling up** 也是一个非常有价值的问题。  
  
### 在强化学习（RL）中的优势
基于辅助预测 head 实现的 MTP 模型在 RL 训练的时候主要仍然是在优化next token，并且需要设计辅助的loss以保证辅助head能够持续适配不断改进的主模型。相比之下，因果扩散语言模型的优势在于，**能够直接优化并行解码的策略本身，而不只是next token。**[不讲人话] 如果要求模型在连续并行解码的方式下输出（单次前向可同时解码一串连续 Token，但中间不允许跳过未解码的 [Mask]。本质上是KV 需要固定，在不同轮次的前向过程中一致），那么可以通过在模型 rollout 的后面加上等长的 [MASK] 后缀，并且使用基于解码轨迹的 Attention Mask 构造，实现在一次前向过程中 token 生成条件概率的精确计算。[尝试人话] 用大白话讲，模型推理策略可以通过一次前向准确计算（参考图二），不再需要使用估计的方法，于是可以直接复用 AR 模型的 RL框架 。  
  
<img src="/assets/img/blog/shortcut-dlm/cdlm_rl.png" alt="图二" class="img-fluid" style="display: block; margin: 0 auto; width: 100%; max-width: 760px; height: auto;">

<div class="caption" style="text-align: center; font-size: 0.875em; opacity: 0.7;">图二：对于推理（rollout）策略的准确计算</div>
  
### 推理与扩散（猜测）
语言模型的推理这个概念想要解释清楚特别难。比较共识的说法是，语言模型推理是通过引导语言模型模仿人类思考的文本，最终实现答案预测准确率的提升（用生成的长度换取输出的准确率）。这个结果导向的解释缺失了一部分内涵。能够通过模仿人类推理文本以实现答案质量提升，很大程度上说明了作为训练数据的推理文本当中存在一些特质。推理文本的一个重要特征是结构性。代码文本存在极强的结构性，模型能够很好的学到这个结构。任意顺序解码让模型推理拥有更高的自由度，但也打破了推理文本内部从左向右的显式结构。Causal DLM 可以在保留文本从左到右这个结构的前提下还能并行输出，或许更符合人类思考的方式，毕竟我们每次不止思考一个单词，也很难跳着思考。  
  
### 后话
把 Causal DLM 称为“捷径”，是因为这类范式处于一个甜点位（有点“骑墙派”）：既能享受 AR 的成熟基建，又继承了 Diffusion 的并行能力。Causal DLM 拥有成为下一个范式的潜质，原生支持MTP，Infra 友好，并且有很大的 Scaling 潜质。不过扩散语言模型还有很长的路要走，毕竟他的竞争对手自回归实在太强了。等待扩散语言模型的下一个转折点。  
  
*写于 2026 年 12 月 8 日*  
  
### 参考文献
[1] Zanlin Ni et al. *The Flexibility Trap: Rethinking the Value of Arbitrary Order in Diffusion Language Models*. ICML 2026 (Outstanding Paper), arXiv:2601.15165.  
[2] Aiwei Liu et al. *WeDLM: Reconciling Diffusion Language Models with Standard Causal Attention for Fast Inference*. ICML 2026 (Oral), arXiv:2512.22737.  
[3] Qi He et al. *cd1: Reinforcing Causal Diffusion Language Models with Exact Likelihood Policy Optimization over Contiguous Parallel Decoding*. arXiv:2612.11346, 2026.  
[4] Anastasios Gerontopoulos et al. *Multi-Token Prediction Needs Registers*. NeurIPS 2025, arXiv:2505.10518.  
[5] Mohammad Samragh et al. *Your LLM Knows the Future: Uncovering Its Multi-Token Prediction Potential*. arXiv:2507.11851, 2025.
