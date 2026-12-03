# JavaScript and TypeScript
## Allowed comments
- JSDoc/TSDoc on the exported public API of a package.
- `// eslint-disable-next-line <rule> -- <reason>`. Name the rule and give a reason. Prefer fixing the code.
- `// @ts-expect-error <reason>`. Do not use `// @ts-ignore`.
- `// prettier-ignore`, `/// <reference ... />`, and license headers if the project requires them.

## Naming
- Variables and functions: camelCase. Classes, types, interfaces, enums, React components: PascalCase.
- Module-level constants with fixed values: UPPER_SNAKE_CASE. Other `const` bindings: camelCase.
- Booleans start with `is`, `has`, `can`, or `should`: `isOverdue`, `hasAccess`.
- Event handlers: `handleClick` for the function, `onClick` for the prop.
- React hooks start with `use`: `useInvoices`.
- Do not prefix interfaces with `I` or types with `T`.
- File names: follow the project convention. If there is none, use kebab-case, and PascalCase for component files.

## Types
- Do not use `any` to avoid naming a type. Name the type, or use `unknown` and narrow it.

## ESLint
- After you edit a JS or TS file, a hook runs ESLint and reports errors. Fix every error.
- Do not change the ESLint config to remove an error unless the user asks.

## Comment check
- After you edit a JS or TS file, a hook reports the added comments that are not allowed. Delete them.
