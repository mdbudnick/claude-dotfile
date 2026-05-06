---
name: proxima-nestjs
description: Conventions for adding NestJS endpoints, submodules, and domains to the Proxima Platform repo — controllers, services, repositories, DTOs, service.spec tests, @RequiresEntitlement + entitlement YAML updates, and docs/api.yml updates. Use whenever a request touches apps/proxima-platform/src/domains or involves new/changed endpoints in this repo.
---

# Proxima NestJS Skill

Use this skill in the `proxima-platform` repo whenever the task involves:
- Adding/modifying an HTTP endpoint under `apps/proxima-platform/src/domains/**`
- Creating a new submodule or domain
- Exposing data from one domain's service to another
- Changing request/response DTOs

The pre-commit hook runs `pnpm build && pnpm lint && pnpm typecheck`. Fix everything before committing.

---

## 1. Submodule decision rubric

**One submodule per database table.** Each table gets its own directory with module/controller/service/repository/spec/dto.

**Group related submodules under a parent module** that only does `imports:`. Examples:
- `creative-engine/creative-engine.module.ts` imports `avatars/avatar/avatars.module.ts`, `backgrounds/background/backgrounds.module.ts`, `creative-strategies/creative-strategies.module.ts`, etc.
- `brand-profile/brand-profile.module.ts` imports `brand-overview/`, `brand-tags/`, `testimonials/`, `brand-profile-statistics/`.
- `brand-profile/brand-tags/brand-tags.module.ts` itself groups three sub-submodules (`tags/`, `tag-mapping/`, `tag-relevance/`) into one module — pattern repeats recursively when tables are tightly related.

**Parent module is registered in `app.module.ts`**, submodules are not.

**Decision tree:**
- New table → new submodule directory with full file set.
- New endpoint on existing table → add handler to existing controller/service.
- Need data from another domain's table → `imports: [OtherModule]` in your module, inject its exported service. **Never** re-declare a foreign table in your repository.

---

## 2. File layout for a submodule

```
<submodule-name>/
├── <submodule-name>.module.ts
├── <submodule-name>.controller.ts
├── <submodule-name>.service.ts
├── <submodule-name>.repository.ts
├── <submodule-name>.types.ts        # optional: shared types/enums
├── <submodule-name>.constants.ts    # optional: constants, page sizes, etc.
├── __tests__/
│   └── <submodule-name>.service.spec.ts
└── dto/
    ├── create-<submodule-name>.dto.ts
    ├── update-<submodule-name>.dto.ts
    ├── <submodule-name>-response.dto.ts
    └── get-all-<submodule-names>-response.dto.ts
```

Kebab-case filenames. One DTO class/interface per file. Tests live in `__tests__/`.

---

## 3. Module template

```ts
import { Module } from '@nestjs/common';
import { FooController } from './foo.controller';
import { FooService } from './foo.service';
import { FooRepository } from './foo.repository';

@Module({
  providers: [FooService, FooRepository],
  controllers: [FooController],
  exports: [FooService]  // only if another module needs to inject it
})
export class FooModule {}
```

Parent module (no providers/controllers, only imports):

```ts
@Module({
  imports: [FooModule, BarModule, BazModule],
  providers: [],
  exports: []
})
export class CreativeEngineModule {}
```

---

## 4. Controller template

Controllers stay thin — no business logic. Every endpoint has `@RequiresEntitlement`.

```ts
import { Controller, Get, Put, Param, Body, HttpCode, HttpStatus } from '@nestjs/common';
import { RequiresEntitlement } from '@innovationdepartment/proxima-nestjs-commons';
import { FooService } from './foo.service';
import { UpsertFooDto } from './dto/upsert-foo.dto';
import { FooResponseDto } from './dto/foo-response.dto';

@Controller('brand/:brandId/foo')
export class FooController {
  constructor(private readonly service: FooService) {}

  @Get()
  @RequiresEntitlement({ service: 'proxima.brands', permission: 'read:foo' })
  async getFoo(@Param('brandId') brandId: string): Promise<FooResponseDto | null> {
    return this.service.getFoo(brandId);
  }

  @Put()
  @RequiresEntitlement({ service: 'proxima.brands', permission: 'create:foo' })
  @HttpCode(HttpStatus.NO_CONTENT)
  async upsertFoo(@Param('brandId') brandId: string, @Body() dto: UpsertFooDto): Promise<void> {
    await this.service.upsertFoo(brandId, dto);
  }
}
```

Rules:
- Path params via `@Param()`, request body via `@Body() dto: <X>Dto`. **Always** type the body as a DTO class.
- Return a response DTO (or `void` + `@HttpCode(HttpStatus.NO_CONTENT)` when there's nothing to return).
- Add `internalOnly: true` in the entitlement for Nova-only routes: `@RequiresEntitlement({ service: 'proxima.brands', permission: 'read:avatar', internalOnly: true })`.

---

## 5. Service template

All business logic lives here. Private helpers at the bottom of the file.

```ts
import { Injectable } from '@nestjs/common';
import { LoggerFactory, ContextLogger } from '@innovationdepartment/proxima-nestjs-commons';
import { FooRepository } from './foo.repository';
import { UpsertFooDto } from './dto/upsert-foo.dto';
import { FooResponseDto } from './dto/foo-response.dto';
import { Foo } from '@innovationdepartment/proxima-platform-commons/db';

@Injectable()
export class FooService {
  private readonly logger: ContextLogger;

  constructor(
    readonly loggerFactory: LoggerFactory,
    private readonly repository: FooRepository
  ) {
    this.logger = loggerFactory.getLogger(FooService.name);
  }

  async getFoo(brandId: string): Promise<FooResponseDto | null> {
    const entity = await this.repository.findByBrandId(brandId);
    return entity ? this.toResponseDto(entity) : null;
  }

  async upsertFoo(brandId: string, dto: UpsertFooDto): Promise<void> {
    this.logger.log(`Upserting foo for brand ${brandId}`);
    await this.repository.upsert(brandId, dto);
  }

  private toResponseDto(entity: Foo): FooResponseDto {
    return { brandId: entity.brandId, /* ... */ };
  }
}
```

Cross-domain: if you need creative-strategies data inside creative-classification, add `CreativeStrategiesModule` to `imports` in `creative-classification.module.ts` and inject `CreativeStrategiesService`. **Never** import `creativeStrategyTable` into `CreativeClassificationRepository`.

Use `@Transactional` decorator for multi-write atomicity.

---

## 6. Repository template

```ts
import { Inject, Injectable } from '@nestjs/common';
import { DATABASE_TOKEN } from '@innovationdepartment/proxima-nestjs-commons';
import {
  Database,
  fooTable,
  Foo,
  NewFoo
} from '@innovationdepartment/proxima-platform-commons/db';
import { eq } from 'drizzle-orm';

@Injectable()
export class FooRepository {
  constructor(@Inject(DATABASE_TOKEN) private readonly db: Database) {}

  async findByBrandId(brandId: string): Promise<Foo | undefined> {
    return this.db.query.fooTable.findFirst({ where: eq(fooTable.brandId, brandId) });
  }

  async upsert(brandId: string, fields: Omit<NewFoo, 'brandId'>): Promise<Foo> {
    const [row] = await this.db
      .insert(fooTable)
      .values({ brandId, ...fields })
      .onConflictDoUpdate({
        target: [fooTable.brandId],
        set: { ...fields, updatedAt: new Date() }
      })
      .returning();
    return row;
  }
}
```

Only this submodule's own table belongs here. Foreign data comes through another service (§ 5).

---

## 7. DTOs

**Request DTO** — class with `class-validator`:

```ts
import { IsString, IsNotEmpty, IsArray, ValidateNested, IsBoolean } from 'class-validator';
import { Type } from 'class-transformer';

export class ProductDto {
  @IsString() @IsNotEmpty() name!: string;
  @IsString() @IsNotEmpty() description!: string;
}

export class UpsertFooDto {
  @IsString() @IsNotEmpty() overview!: string;
  @IsArray() @ValidateNested({ each: true }) @Type(() => ProductDto) products!: ProductDto[];
  @IsBoolean() isKidsBrand!: boolean;
}
```

**Response DTO** — interface, no validation:

```ts
export interface FooResponseDto {
  brandId: string;
  overview: string;
  products: { name: string; description: string }[];
  createdAt: string;
  updatedAt: string;
}

export interface GetAllFoosResponseDto {
  foos: FooResponseDto[];
}
```

One DTO per file. Naming: `Create<X>Dto`, `Update<X>Dto`, `Upsert<X>Dto`, `<X>ResponseDto`, `GetAll<Xs>ResponseDto`.

---

## 8. types.ts and constants.ts

- `<submodule>.constants.ts` — any numeric or string literal that otherwise becomes a magic value. Example: `export const PAGE_SIZE_DEFAULT = 25;`
- `<submodule>.types.ts` — enums and shared types that are used across multiple files in the submodule or exported outward.

---

## 9. service.spec.ts (required for every service)

```ts
import { createTestModule } from '@test/test-utils';
import { insertTestBrand } from '@test/integration-test-helpers';
import { FooService } from '../foo.service';
import { FooModule } from '../foo.module';
import { Database, brandTable, fooTable } from '@innovationdepartment/proxima-platform-commons/db';
import { eq } from 'drizzle-orm';

describe('FooService (integration)', () => {
  let service: FooService;
  let testDb: Database;
  let testBrandId: string;

  beforeAll(async () => {
    const { instance, db } = await createTestModule<FooService>({
      moduleToTest: FooModule,
      exportedProviderToken: FooService
    });
    service = instance;
    testDb = db;
    testBrandId = await insertTestBrand(testDb, {
      brandId: 'test-foo-brand',
      name: 'Test Foo',
      domain: 'https://test-foo.com'
    });
  });

  afterEach(async () => {
    await testDb.delete(fooTable).where(eq(fooTable.brandId, testBrandId));
  });

  afterAll(async () => {
    await testDb.delete(brandTable).where(eq(brandTable.brandId, testBrandId));
  });

  it('returns null when no row exists', async () => {
    expect(await service.getFoo(testBrandId)).toBeNull();
  });
});
```

Rules:
- Real Postgres via testcontainers — **do not mock the DB**.
- `beforeAll` seeds prerequisites (brand FK, etc.), `afterEach` wipes scoped rows, `afterAll` wipes the brand.
- Always add a spec — the service test is non-negotiable.

---

## 10. Entitlements YAML update

Every new `{ service: 'proxima.X', permission: 'action:Y' }` must be registered in the YAML files under `apps/proxima-platform/data/entitlements/`:

1. `roles/admin.yml` — add under the service block.
2. `roles/read-only.yml` — add read-scoped permissions (`read:*`).
3. `internal/*.yml` — add only if M2M or Nova internal callers need it (`proxima-services.yml`, `google-group-proxima-qa-admin.yml`, `google-group-proxima-users.yml`).

Example (`admin.yml`):

```yaml
proxima.brands:
  - read:brand
  - read:avatar
  - read:foo            # new
  - create:foo          # new
```

Before inventing a new permission string, grep existing YAML — reuse when the semantic fits.

---

## 11. docs/api.yml update (required for any endpoint/DTO change)

[apps/proxima-platform/docs/api.yml](apps/proxima-platform/docs/api.yml) is OpenAPI 3.0.3.

For every new/changed endpoint, add:

```yaml
'/brand/{brandId}/foo':
  get:
    operationId: getFoo
    summary: Get foo for a brand
    description: Returns foo data for the given brand.
    tags:
      - brand-profile
    parameters:
      - name: brandId
        in: path
        required: true
        schema:
          type: string
    responses:
      '200':
        description: Foo found
        content:
          application/json:
            schema:
              $ref: '#/components/schemas/FooResponse'
      '401':
        $ref: '#/components/responses/401'
      '403':
        $ref: '#/components/responses/403'
      '404':
        $ref: '#/components/responses/404'
```

Define the schema under `components/schemas/<Name>` (not inline):

```yaml
components:
  schemas:
    FooResponse:
      type: object
      required: [brandId, overview, createdAt]
      properties:
        brandId:
          type: string
          example: brand-123
        overview:
          type: string
          example: Description of foo
        createdAt:
          type: string
          format: date-time
    GetAllFoosResponse:
      type: object
      required: [foos]
      properties:
        foos:
          type: array
          items:
            $ref: '#/components/schemas/FooResponse'
```

Tags must match an existing tag group at the top of `api.yml` (`users`, `brands`, `entitlements`, `brand-profile`, `creative-engine`, `conversion-intelligence`).

Response codes reuse: `$ref: '#/components/responses/<code>'` for `400`, `401`, `403`, `404`, `406`, `415`.

---

## 12. Before committing

1. `pnpm typecheck`
2. `pnpm -r lint --fix`
3. `pnpm test`

Pre-commit hook runs all three plus `pnpm build`. Fixing proactively is faster than the block-and-retry loop.
