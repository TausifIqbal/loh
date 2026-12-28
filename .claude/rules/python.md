---
paths:
  - "**/*.py"
  - "**/pyproject.toml"
---

# Python rules

## Standard and toolchain

- Python 3.11+.
- Style: PEP 8


## Code style

- Prefer f-strings over `.format()` or `%`.
- Prefer enums or named constants over magic strings and numbers.
- Use `typing` module annotations on all function signatures.
- Use `logging` module, not `print`.
- Throw specific exceptions, not `assert`.
- Remove unused code and commented-out code.

## Classes and methods

- Prefer `@dataclass` to reduce boilerplate. Use dunder methods for standard class functionality.
- Prefer `@staticmethod` on a class over module-level functions when semantically linked.
- Private members and methods prefixed with `_`.
- Docstrings required on methods and classes (including parameters and exceptions).
- Return `@dataclass` or `NamedTuple` instead of long tuples.
- Break up long methods. Reduce parameter count by grouping into `@dataclass` config objects.

## File organization

- Separate files/modules by concern. Prefer one class per module unless tightly related.
- Remove duplicated code.
- Driver scripts (with CLI args) at the top level of a package; supporting classes in submodules.