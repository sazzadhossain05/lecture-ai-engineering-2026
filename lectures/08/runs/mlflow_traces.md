# Traces per run (MLflow tracing of Pydantic AI)

## 1. step1-reference (3 traces; the first 3 are shown)

Question: What are the five stages of AI engineering described in Lecture 01?
```text
Agent.run_sync  (3359 ms)
  Agent.run  (3033 ms)
    GoogleModel.request  (1067 ms)
    search_materials  (824 ms)  -> 5 results: Lecture 1 · translated PDF p.34; Lecture 1 · translated PDF p.54; Lecture 1 · translated PDF p.51; Lecture 1 · translated PDF p.63; Lecture 1 · translated PDF p.53
    GoogleModel.request  (1129 ms)
```
Answer starts: According to Lecture 01, AI engineering is a cycle consisting of the following five stages (Lecture 1 · translated PDF p.34):

1. **Problem formulation**: Define inputs and outputs, define evaluation,

Question: According to Lecture 02, what does LoRA freeze and what does it train?
```text
Agent.run_sync  (2128 ms)
  Agent.run  (2123 ms)
    GoogleModel.request  (511 ms)
    search_materials  (731 ms)  -> 5 results: Lecture 2 · Japanese source p.52 · corresponding translated PDF p.75; Lecture 2 · Japanese source p.60; Lecture 2 · Japanese source p.51; Lecture 2 · Japanese source p.61; Lecture 2 · Japanese source p.54
    GoogleModel.request  (861 ms)
```
Answer starts: According to Lecture 02 (Lecture 2 · Japanese source p.52):

* **What it freezes:** It freezes the original weights of the model (the base model).
* **What it trains:** It trains only a small change o

Question: How did Lecture 03 describe the loop in an agent?
```text
Agent.run_sync  (4047 ms)
  Agent.run  (4028 ms)
    GoogleModel.request  (430 ms)
    search_materials  (525 ms)  -> 5 results: Lecture 3 · translated PDF p.12; Lecture 3 · translated PDF p.26; Lecture 3 · translated PDF p.25; Lecture 3 · translated PDF p.18; Lecture 3 · translated PDF p.20
    GoogleModel.request  (458 ms)
    search_materials  (539 ms)  -> 5 results: Lecture 3 · translated PDF p.18; Lecture 3 · translated PDF p.20; Lecture 3 · translated PDF p.21; Lecture 3 · translated PDF p.12; Lecture 3 · translated PDF p.19
    GoogleModel.request  (2056 ms)
```
Answer starts: Lecture 03 describes the agent loop and its behaviors across several key dimensions:

* **Basic Structure:** In Part 2, the loop is described as an automated cycle where tool results are fed back into

## 2. no-citations (3 traces; the first 3 are shown)

Question: What are the five stages of AI engineering described in Lecture 01?
```text
Agent.run_sync  (2545 ms)
  Agent.run  (2477 ms)
    GoogleModel.request  (523 ms)
    search_materials  (749 ms)  -> 5 results: Lecture 1 · translated PDF p.34; Lecture 1 · translated PDF p.54; Lecture 1 · translated PDF p.51; Lecture 1 · translated PDF p.32; Lecture 1 · translated PDF p.37
    GoogleModel.request  (1193 ms)
```
Answer starts: According to Lecture 01, AI engineering is a cycle consisting of the following five stages:

1. **Problem formulation** (e.g., defining inputs and outputs, defining evaluation, and estimating feasibil

Question: According to Lecture 02, what does LoRA freeze and what does it train?
```text
Agent.run_sync  (2227 ms)
  Agent.run  (2217 ms)
    GoogleModel.request  (439 ms)
    search_materials  (865 ms)  -> 5 results: Lecture 2 · Japanese source p.52 · corresponding translated PDF p.75; Lecture 2 · Japanese source p.51; Lecture 2 · Japanese source p.60; Lecture 2 · translated PDF p.79; Lecture 2 · Japanese source p.54
    GoogleModel.request  (890 ms)
```
Answer starts: According to Lecture 02 (pages 51 and 52), LoRA:

* **Freezes:** The original weights ($W$) of the base model, leaving them unchanged (not trained).
* **Trains:** Only small added components—specifica

Question: How did Lecture 03 describe the loop in an agent?
```text
Agent.run_sync  (2259 ms)
  Agent.run  (2248 ms)
    GoogleModel.request  (512 ms)
    search_materials  (747 ms)  -> 5 results: Lecture 3 · translated PDF p.12; Lecture 3 · translated PDF p.21; Lecture 3 · translated PDF p.18; Lecture 3 · translated PDF p.19; Lecture 3 · translated PDF p.20
    GoogleModel.request  (974 ms)
```
Answer starts: According to Lecture 03 (specifically Part 2, page 12), the agent loop works by automatically feeding tool results back into the model. 

The process involves three main components interacting in a cy

## 3. restored (3 traces; the first 3 are shown)

Question: What are the five stages of AI engineering described in Lecture 01?
```text
Agent.run_sync  (2080 ms)
  Agent.run  (2032 ms)
    GoogleModel.request  (481 ms)
    search_materials  (577 ms)  -> 5 results: Lecture 1 · translated PDF p.34; Lecture 1 · translated PDF p.54; Lecture 1 · translated PDF p.51; Lecture 1 · translated PDF p.63; Lecture 1 · translated PDF p.53
    GoogleModel.request  (962 ms)
```
Answer starts: According to Lecture 01, AI engineering is a cycle consisting of the following five stages (Lecture 1 · translated PDF p.34):

1. **Problem formulation** (e.g., defining inputs/outputs, defining evalu

Question: According to Lecture 02, what does LoRA freeze and what does it train?
```text
Agent.run_sync  (2086 ms)
  Agent.run  (2068 ms)
    GoogleModel.request  (425 ms)
    search_materials  (779 ms)  -> 5 results: Lecture 2 · Japanese source p.52 · corresponding translated PDF p.75; Lecture 2 · Japanese source p.60; Lecture 2 · Japanese source p.51; Lecture 2 · Japanese source p.61; Lecture 2 · Japanese source p.54
    GoogleModel.request  (852 ms)
```
Answer starts: According to Lecture 02 (p. 52 and p. 51), LoRA:

* **Freezes:** The original base model weights ($W$).
* **Trains:** Only a small change or delta represented by small, thin matrices (referred to as m

Question: How did Lecture 03 describe the loop in an agent?
```text
Agent.run_sync  (3808 ms)
  Agent.run  (3797 ms)
    GoogleModel.request  (570 ms)
    search_materials  (521 ms)  -> 5 results: Lecture 3 · translated PDF p.12; Lecture 3 · translated PDF p.18; Lecture 3 · translated PDF p.20; Lecture 3 · translated PDF p.4; Lecture 3 · translated PDF p.21
    GoogleModel.request  (486 ms)
    search_materials  (708 ms)  -> 5 results: Lecture 3 · translated PDF p.18; Lecture 3 · translated PDF p.12; Lecture 3 · translated PDF p.21; Lecture 3 · translated PDF p.20; Lecture 3 · translated PDF p.54
    GoogleModel.request  (1489 ms)
```
Answer starts: Lecture 03 describes the agent loop and its mechanics through several key concepts across the lecture:

* **Basic Tool Loop:** The loop operates by having the model write the next action, the harness 

## 4. backup-model (10 traces; the first 3 are shown)

Question: What are the five stages of AI engineering described in Lecture 01?
```text
Agent.run_sync  (3875 ms)
  Agent.run  (3830 ms)
    GoogleModel.request  (1388 ms)
    search_materials  (709 ms)  -> 5 results: Lecture 1 · translated PDF p.34; Lecture 1 · translated PDF p.54; Lecture 1 · translated PDF p.51; Lecture 1 · translated PDF p.63; Lecture 1 · translated PDF p.53
    GoogleModel.request  (1721 ms)
```
Answer starts: According to Lecture 01, AI engineering is described as a cycle consisting of the following five stages:

1.  **Problem formulation**: Defining inputs and outputs, defining evaluation, and estimating 

Question: According to Lecture 02, what does LoRA freeze and what does it train?
```text
Agent.run_sync  (12620 ms)
  Agent.run  (12614 ms)
    GoogleModel.request  (10240 ms)
    search_materials  (532 ms)  -> 5 results: Lecture 2 · Japanese source p.52 · corresponding translated PDF p.75; Lecture 2 · Japanese source p.51; Lecture 2 · Japanese source p.60; Lecture 2 · Japanese source p.61; Lecture 2 · translated PDF p.79
    GoogleModel.request  (1828 ms)
```
Answer starts: According to Lecture 2 (p. 52), the Low-Rank Adaptation (LoRA) method works as follows:

*   **What it freezes:** The original weights of the base model are frozen and not trained.
*   **What it train

Question: How did Lecture 03 describe the loop in an agent?
```text
Agent.run_sync  (4895 ms)
  Agent.run  (4883 ms)
    GoogleModel.request  (1806 ms)
    search_materials  (533 ms)  -> 5 results: Lecture 3 · translated PDF p.18; Lecture 3 · translated PDF p.12; Lecture 3 · translated PDF p.20; Lecture 3 · translated PDF p.21; Lecture 3 · translated PDF p.54
    GoogleModel.request  (2523 ms)
```
Answer starts: Lecture 03 describes the loop in an agent primarily as a mechanism where tool results are automatically fed back to the model (Lecture 3, p.12).

This process is broken down into a three-step cycle in

## 5. main-model-3-rounds (10 traces; the first 3 are shown)

Question: What are the five stages of AI engineering described in Lecture 01?
```text
Agent.run_sync  (2177 ms)
  Agent.run  (2131 ms)
    GoogleModel.request  (453 ms)
    search_materials  (540 ms)  -> 5 results: Lecture 1 · translated PDF p.34; Lecture 1 · translated PDF p.54; Lecture 1 · translated PDF p.51; Lecture 1 · translated PDF p.63; Lecture 1 · translated PDF p.53
    GoogleModel.request  (1126 ms)
```
Answer starts: According to Lecture 01, AI engineering is described as a cycle consisting of the following five stages (Lecture 1 · translated PDF p.34):

1. **Problem formulation** (defining inputs and outputs, def

Question: According to Lecture 02, what does LoRA freeze and what does it train?
```text
Agent.run_sync  (2291 ms)
  Agent.run  (2273 ms)
    GoogleModel.request  (619 ms)
    search_materials  (727 ms)  -> 5 results: Lecture 2 · Japanese source p.52 · corresponding translated PDF p.75; Lecture 2 · Japanese source p.60; Lecture 2 · Japanese source p.51; Lecture 2 · Japanese source p.61; Lecture 2 · Japanese source p.54
    GoogleModel.request  (904 ms)
```
Answer starts: According to Lecture 02 (Lecture 2 · Japanese source p.52, corresponding translated PDF p.75), LoRA:

* **Freezes:** The original model weights ($W$), leaving them unchanged and not trained.
* **Train

Question: How did Lecture 03 describe the loop in an agent?
```text
Agent.run_sync  (3641 ms)
  Agent.run  (3630 ms)
    GoogleModel.request  (433 ms)
    search_materials  (562 ms)  -> 5 results: Lecture 3 · translated PDF p.12; Lecture 3 · translated PDF p.26; Lecture 3 · translated PDF p.25; Lecture 3 · translated PDF p.18; Lecture 3 · translated PDF p.20
    GoogleModel.request  (535 ms)
    search_materials  (549 ms)  -> 5 results: Lecture 3 · translated PDF p.12; Lecture 3 · translated PDF p.25; Lecture 3 · translated PDF p.21; Lecture 3 · translated PDF p.26; Lecture 3 · translated PDF p.20
    GoogleModel.request  (1523 ms)
```
Answer starts: Lecture 03 describes the agent loop primarily as a mechanism where **tool results are fed back to the model automatically** (Lecture 3, translated PDF p. 12). 

Specifically, the loop involves three k

## 6. new-rule (3 traces; the first 3 are shown)

Question: What are the five stages of AI engineering described in Lecture 01?
```text
Agent.run_sync  (2578 ms)
  Agent.run  (2500 ms)
    GoogleModel.request  (756 ms)
    search_materials  (730 ms)  -> 5 results: Lecture 1 · translated PDF p.34; Lecture 1 · translated PDF p.54; Lecture 1 · translated PDF p.51; Lecture 1 · translated PDF p.63; Lecture 1 · translated PDF p.53
    GoogleModel.request  (1000 ms)
```
Answer starts: According to Lecture 01, AI engineering is a cycle consisting of the following five stages (Lecture 1 · translated PDF p.34):

1. **Problem formulation** (e.g., defining inputs and outputs, defining e

Question: According to Lecture 02, what does LoRA freeze and what does it train?
```text
Agent.run_sync  (2028 ms)
  Agent.run  (2021 ms)
    GoogleModel.request  (405 ms)
    search_materials  (533 ms)  -> 5 results: Lecture 2 · Japanese source p.52 · corresponding translated PDF p.75; Lecture 2 · Japanese source p.60; Lecture 2 · Japanese source p.51; Lecture 2 · Japanese source p.61; Lecture 2 · Japanese source p.54
    GoogleModel.request  (1063 ms)
```
Answer starts: According to Lecture 02 (Lecture 2 · Japanese source p.52/p.51), LoRA:

* **Freezes:** The original base model weights ($W$).
* **Trains:** Only a small change or delta represented by small, thin matr

Question: How did Lecture 03 describe the loop in an agent?
```text
Agent.run_sync  (3345 ms)
  Agent.run  (3326 ms)
    GoogleModel.request  (375 ms)
    search_materials  (546 ms)  -> 5 results: Lecture 3 · translated PDF p.12; Lecture 3 · translated PDF p.18; Lecture 3 · translated PDF p.20; Lecture 3 · translated PDF p.4; Lecture 3 · translated PDF p.21
    GoogleModel.request  (445 ms)
    search_materials  (509 ms)  -> 5 results: Lecture 3 · translated PDF p.12; Lecture 3 · translated PDF p.10; Lecture 3 · translated PDF p.23; Lecture 3 · translated PDF p.25; Lecture 3 · translated PDF p.26
    GoogleModel.request  (1433 ms)
```
Answer starts: According to Lecture 03, the agent loop is described as a process where **tool results are fed back to the model automatically** (Lecture 3, p. 12). 

The mechanics of this loop involve three main com
