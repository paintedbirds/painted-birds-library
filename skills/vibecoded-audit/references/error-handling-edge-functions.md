# Error Handling in Edge Functions

> Source: https://github.com/goldbergyoni/nodebestpractices — Sections 2.2, 2.3, 2.4, 2.11
> Adapted for Deno/TypeScript edge functions. The most common error handling failure in vibecoded Supabase stacks is treating ALL errors the same and leaking stack traces to clients.

---

## The Two Types of Errors

This is the most important distinction. Get it wrong and you either restart the function for a simple validation failure or — worse — keep serving requests from a corrupted state.

| Type | Definition | Examples | Action |
|---|---|---|---|
| **Operational** | Known, expected failures. The app understands what happened. | Invalid input, DB record not found, rate limit exceeded, 3rd-party timeout | Handle gracefully, return a structured error response, DO NOT restart |
| **Catastrophic** | Unknown, programmer errors. The app is in an undefined state. | Uncaught exceptions, `cannot read property of undefined`, assertion failures | Log with full context, return 500, let the runtime restart |

**In Deno edge functions:** the runtime restarts the isolate on unhandled rejection. This is correct behavior for catastrophic errors. For operational errors, you should catch them explicitly and return a structured response — don't let them bubble to the runtime.

---

## Typed App Error Class

Every error thrown inside an edge function should be typed. This removes guesswork in the catch block and makes the distinction explicit.

```typescript
// _shared/errors.ts — shared across all edge functions

export class AppError extends Error {
  readonly isOperational: boolean
  readonly statusCode: number
  readonly code: string

  constructor(message: string, statusCode: number, code: string, isOperational = true) {
    super(message)
    this.name = 'AppError'
    this.statusCode = statusCode
    this.code = code
    this.isOperational = isOperational
    Error.captureStackTrace(this, this.constructor)
  }
}

// Concrete operational errors — throw these anywhere in your code
export class ValidationError extends AppError {
  constructor(message: string) {
    super(message, 400, 'VALIDATION_ERROR')
  }
}

export class NotFoundError extends AppError {
  constructor(resource: string) {
    super(`${resource} not found`, 404, 'NOT_FOUND')
  }
}

export class UnauthorizedError extends AppError {
  constructor(message = 'Unauthorized') {
    super(message, 401, 'UNAUTHORIZED')
  }
}

export class RateLimitError extends AppError {
  constructor() {
    super('Too many requests', 429, 'RATE_LIMITED')
  }
}
```

---

## Centralized Error Handler

Every entry point (every Hono route, every `Deno.serve` handler) should funnel to one error handler. Not one per route — one total.

```typescript
// _shared/error-handler.ts

import { AppError } from './errors.ts'

interface ErrorContext {
  requestId?: string
  path?: string
  method?: string
}

export function handleError(err: unknown, ctx: ErrorContext = {}): Response {
  // Operational errors — known, handle gracefully
  if (err instanceof AppError && err.isOperational) {
    console.warn(JSON.stringify({
      level: 'warn',
      code: err.code,
      message: err.message,
      ...ctx,
    }))
    return Response.json(
      { error: err.code, message: err.message },
      { status: err.statusCode }
    )
  }

  // Catastrophic errors — unknown, log everything, return generic 500
  const errorId = crypto.randomUUID()
  console.error(JSON.stringify({
    level: 'error',
    errorId,
    message: err instanceof Error ? err.message : 'Unknown error',
    stack: err instanceof Error ? err.stack : undefined,
    ...ctx,
  }))

  // NEVER expose internal error details to the client
  return Response.json(
    { error: 'INTERNAL_ERROR', errorId },
    { status: 500 }
  )
}
```

---

## Wiring It Into a Hono Handler

```typescript
// supabase/functions/booking/index.ts
import { Hono } from 'jsr:@hono/hono'
import { handleError } from '../_shared/error-handler.ts'
import { ValidationError, UnauthorizedError } from '../_shared/errors.ts'

const app = new Hono()

app.post('/booking', async (c) => {
  try {
    const body = await c.req.json()

    // Fail fast — validate at the boundary
    if (!body.serviceId || !body.datetime) {
      throw new ValidationError('serviceId and datetime are required')
    }

    const jwt = c.req.header('Authorization')?.replace('Bearer ', '')
    if (!jwt) throw new UnauthorizedError()

    // ... business logic

    return c.json({ bookingId: result.id }, 201)

  } catch (err) {
    return handleError(err, {
      path: '/booking',
      method: 'POST',
    })
  }
})

Deno.serve(app.fetch)
```

---

## Fail Fast: Validate at the Boundary with Zod

**Rule:** The moment request data enters the edge function, validate it completely. Never pass unvalidated data to the domain layer. Use Zod — it throws a structured `ZodError` that maps cleanly to `ValidationError`.

```typescript
import { z } from 'npm:zod'
import { ValidationError } from '../_shared/errors.ts'

const CreateBookingSchema = z.object({
  serviceId: z.string().uuid(),
  staffId: z.string().uuid().optional(),
  datetime: z.string().datetime(),
  customerEmail: z.string().email(),
})

app.post('/booking', async (c) => {
  try {
    const body = await c.req.json()
    
    const result = CreateBookingSchema.safeParse(body)
    if (!result.success) {
      throw new ValidationError(result.error.issues.map(i => i.message).join(', '))
    }

    const { serviceId, staffId, datetime, customerEmail } = result.data
    // data is now typed and validated — safe to use
  } catch (err) {
    return handleError(err, { path: '/booking', method: 'POST' })
  }
})
```

---

## Config Validation at Startup

**Rule:** If a required environment variable is missing, fail at boot — not mid-request. A missing variable that causes partial state writes is far worse than a function that refuses to start.

```typescript
// _shared/config.ts
import { z } from 'npm:zod'

const ConfigSchema = z.object({
  SUPABASE_URL: z.string().url(),
  SUPABASE_SERVICE_ROLE_KEY: z.string().min(1),
  RESEND_API_KEY: z.string().optional(),
})

function loadConfig() {
  const result = ConfigSchema.safeParse({
    SUPABASE_URL: Deno.env.get('SUPABASE_URL'),
    SUPABASE_SERVICE_ROLE_KEY: Deno.env.get('SUPABASE_SERVICE_ROLE_KEY'),
    RESEND_API_KEY: Deno.env.get('RESEND_API_KEY'),
  })

  if (!result.success) {
    // Catastrophic — crash at startup, not mid-request
    console.error('Invalid config:', result.error.issues)
    throw new Error(`Missing required env vars: ${result.error.issues.map(i => i.path).join(', ')}`)
  }

  return result.data
}

// Module-level — evaluated once at cold start
export const config = loadConfig()
```

---

## Test Name Format: 3-Part Structure

From Node best practices — applicable to any test we write for edge functions:

```typescript
// Format: [unit under test] when [circumstances] should [expected result]

describe('POST /booking', () => {
  it('should return 400 when serviceId is missing', async () => { ... })
  it('should return 401 when Authorization header is absent', async () => { ... })
  it('should return 201 and persist booking when all required fields are valid', async () => { ... })
  it('should return 429 when caller exceeds rate limit', async () => { ... })
})
```

This makes a failed CI test self-explanatory without needing to read the test body: "POST /booking → should return 400 when serviceId is missing" tells you exactly what broke.

---

## Error Handling Audit Checklist

Run during Phase 4 (Edge Functions) of the initial audit:

- [ ] Is there a shared `AppError` class or equivalent? Or does each function throw bare strings / generic `new Error`?
- [ ] Is there a centralized error handler, or does each route have its own catch block?
- [ ] Are operational errors (validation, not found, unauthorized) returning structured JSON with a code and message?
- [ ] Are catastrophic errors returning a generic 500 with an `errorId` (NOT the stack trace)?
- [ ] Is Zod (or equivalent) used at the request boundary? Or is unvalidated data passed into the domain layer?
- [ ] Is config validated at startup? Or does the function start with missing env vars and fail mid-request?
- [ ] Do test names follow the 3-part format (unit | circumstances | expected)?

| Finding | Severity |
|---|---|
| Stack traces returned to client | Critical |
| No input validation at boundary | High |
| No distinction between operational and catastrophic errors | High |
| Missing required env var crashes mid-request (not at startup) | High |
| Generic catch blocks that swallow errors silently | High |
| Test names that don't state circumstances + expected result | Low |
