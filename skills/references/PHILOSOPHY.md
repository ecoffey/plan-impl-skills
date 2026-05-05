# Software Design Philosophy
*Derived from "A Philosophy of Software Design" by John Ousterhout*

## Core Principles

1. **Deep Modules** -- Provide powerful functionality through a simple interface. If the interface is nearly as complex as the implementation, the module isn't earning its keep.

2. **Pull Complexity Downward** -- If a task is hard, handle it inside the module rather than forcing callers to deal with it. A module should be internally complex before it makes its users complex.

3. **Information Hiding** -- Each module owns its design decisions (data structures, formats, algorithms). If two modules both know the same implementation detail, that's leakage and a change will break both.

4. **Define Errors Out of Existence** -- Redesign APIs so that "error" cases become valid, well-defined behaviors instead of exceptions. The best exception is the one you don't have to handle.

5. **Strategic Mindset** -- Treat design as an investment, not an afterthought. Working code that creates complexity debt is not a success. Spend time on design that makes the *next* change easier.

## Red Flags

Use this checklist to spot complexity smells in design and code review:

| Red Flag | Description |
| :--- | :--- |
| **Information Leakage** | A design decision is reflected in multiple modules (e.g., two classes both knowing the format of a config file). |
| **Temporal Decomposition** | Structure reflects the order operations happen rather than the nature of the data or logic. |
| **Pass-Through Method** | A method that does almost nothing except call another method -- layers not providing distinct abstractions. |
| **Punting Complexity** | A module avoids a hard problem by throwing an exception or requiring complex caller configuration. |
| **Shallow Module** | An interface nearly as complex as its implementation. |
| **Hard to Name** | If a variable or method is difficult to name precisely, the underlying abstraction is probably poorly defined. |

## High-Level Cross Checks

| Check | Description |
| ----- | ----------- |
| **Correctness** | Does the design maintain existing invariants around correctness? |
| **Performance** | Are there sub-optimal performance implications of the plan? |
| **Data Integrity** | Will existing data (at rest or in-flight) continue to work correctly? |
