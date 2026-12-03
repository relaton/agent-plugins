# Ruby
## Allowed comments
- Magic comments: `# frozen_string_literal: true`, `# encoding:`.
- YARD docs with tags on the public API of a gem, in `lib/`.
- `# rubocop:disable <Cop>` with a reason, on the smallest possible scope. Prefer fixing the code.
- `# :nodoc:`.

## Naming
- Methods and variables: snake_case. Classes and modules: CamelCase. Constants: SCREAMING_SNAKE_CASE.
- Predicate methods end with `?` and do not start with `is_`: `overdue?`, not `is_overdue?`.
- Use `!` only when a non-bang method with the same name exists, and the bang version is the dangerous one.
- Setters use `name=`, not `set_name`. Readers use `name`, not `get_name`.
- File names match the constant they define: `InvoiceReminder` → `invoice_reminder.rb`.
- Rails: follow Rails naming (plural controllers, singular models, `has_many :line_items`).

## RuboCop
- After you edit a Ruby file, a hook runs RuboCop and reports offenses. Fix every offense.
- Do not change `.rubocop.yml` to remove an offense unless the user asks.

## Comment check
- After you edit a Ruby file, a hook reports the added comments that are not allowed. Delete them.
