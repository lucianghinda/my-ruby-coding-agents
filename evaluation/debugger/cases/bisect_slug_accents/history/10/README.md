# slugs

URL slugs for titles.

Run the tests with `ruby bin/test`.

`Slug.unique(title, taken)` adds -2, -3 ... until the slug is free.

Example: `Slug.for("Hello, World!")` gives `hello-world`.
