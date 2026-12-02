---
name: typescript-patterns
description: Best practices for TypeScript types, interfaces, assertions, and type safety. Use when writing or reviewing TypeScript code.
---

# TypeScript Patterns Skill

Best practices for types, interfaces, assertions, and type safety.

## Type Inference vs Explicit Returns

Infer return types for primitives. Be explicit for multi-value returns (tuples, arrays, objects) and custom object types.

```typescript
// ✅ Inferred — primitive return
function calculateTotal(items: OrderItem[]) {
    return items.reduce((sum, item) => sum + item.price, 0);
}

// ✅ Explicit — custom object return
function buildOrder(items: OrderItem[]): Order {
    return { items, total: calculateTotal(items), status: 'pending' };
}

// ✅ Explicit — multi-value return
function parseRange(input: string): [number, number] {
    const [start, end] = input.split('-').map(Number);
    return [start, end];
}
```

**Why:** Inference catches implicit coercion bugs on primitives, while explicit annotations on object and multi-value returns lock in the shape at the function boundary so callers get stable contracts and errors surface where the mistake was made.

## Runtime Type Assertions

Never hard cast from `JSON.parse`. Validate at runtime.
```typescript
// ❌ Hard cast
const value: MyType = JSON.parse(message);

// ✅ Runtime assertion
function isMyType(value: unknown): value is MyType {
    return typeof value === 'object' &&
        value !== null &&
        typeof (<MyType>value).prop === 'string';
}

const value = JSON.parse(message);
assert(isMyType(value), 'Invalid message format');
```

## Type Assertion Functions
```typescript
// Parameter: 'value' with 'unknown' type
// Always return boolean, never throw
function isStrategy(value: unknown): value is Strategy {
    return typeof value === 'object' &&
        value !== null &&
        typeof (<Strategy>value).name === 'string';
}

// Use with assert
assert(isStrategy(value), 'Value is not a valid Strategy');
```

## Interfaces vs Types
```typescript
// Interface for module-scope object types
export interface Product {
    id: string;
    name: string;
    price: number;
}

// Type for local function-scoped types
function validate(input: unknown) {
    type Result = { errors: string[]; valid: boolean };
    const output: Result = { errors: [], valid: true };
    // ...
}

// Type for unions
type Status = 'pending' | 'active' | 'inactive';
```

## Enums

Use explicit values. Prefer union types for small sets.
```typescript
// ✅ Explicit string enum (4+ values)
export enum TenantModel {
    USER = 'user',
    ORGANIZATION = 'organization',
    EMPLOYER = 'employer'
}

// ✅ Union type (2-3 values)
type Status = 'active' | 'inactive';

// Validate with Object.values
if (!Object.values(AttributionModel).includes(model)) {
    throw new Error('Invalid model');
}
```

## Iteration
```typescript
// ✅ for...of loop
for (const item of items) {
    processItem(item);
}

// ❌ forEach
items.forEach((item) => {
    processItem(item);
});
```

**Why:** `for...of` works with `break`, `continue`, `return`, `await`, and has better debugging/stack traces.

Use `map`/`filter`/`reduce` for transformations, not side effects.

## Chain Readability

Put a blank line between chain stages that do different work, and give any inline type predicate a name.

```typescript
// ❌ Bad: two chains and the return packed together, predicates buried mid-chain
private toResponseMetadata(response: GeminiResponse): GeminiResponseMetadata {
    const steps = response.steps ?? [];
    const webSearchQueries = steps
        .filter(
            (step): step is Extract<(typeof steps)[number], { type: 'google_search_call' }> =>
                step.type === 'google_search_call'
        )
        .flatMap(step => step.arguments.queries ?? []);
    const urlMetadata = steps
        .filter(
            (step): step is Extract<(typeof steps)[number], { type: 'url_context_result' }> =>
                step.type === 'url_context_result'
        )
        .flatMap(step => step.result)
        .filter((result): result is typeof result & { url: string } => typeof result.url === 'string')
        .map(result => ({ retrievedUrl: result.url }));
    return { ... };
}

// ✅ Good: one step per line, stages separated, predicates named
private toResponseMetadata(response: GeminiResponse): GeminiResponseMetadata {
    const steps = response.steps ?? [];

    const webSearchQueries = steps
        .filter(isGoogleSearchCallStep)
        .flatMap(step => step.arguments.queries ?? []);

    const urlMetadata = steps
        .filter(isUrlContextResultStep)
        .flatMap(step => step.result)
        .filter(hasUrl)
        .map(result => ({ retrievedUrl: result.url }));

    return { ... };
}

const isGoogleSearchCallStep = (
    step: GeminiStep
): step is Extract<GeminiStep, { type: 'google_search_call' }> =>
    step.type === 'google_search_call';

const hasUrl = <T extends { url?: string }>(result: T): result is T & { url: string } =>
    typeof result.url === 'string';
```

Rules:
- Blank line between chain stages that do different work.
- A chain long enough to wrap across lines gets a blank line separating it from what follows.
- If a chain needs an inline `Extract<…>` type predicate to typecheck, that predicate wants a name.

**Why:** The blank lines are what let a reader see the pipeline's stages at a glance. Inline type predicates are the worst offender — they push the actual filter condition to a second line and bury it in generics, so the chain reads as type noise rather than as a sequence of steps.

## Import Style
```typescript
// ✅ Namespace imports
import * as mongodb from 'mongodb';
import * as Types from './types/index.js';

// ❌ Default imports
import MongoDB from 'mongodb';
```

## Organization

- Keep types with related code (not in `types/` directories)
- Only export types that are part of public API
- Use `ReturnType` and `Parameters` to access private types