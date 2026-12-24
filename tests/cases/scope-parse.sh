# The Scope parser on its own: what each written form allows and forbids, without a factory run per form.
. "$SRC/runner/lib.sh"
allows()  { check "Scope '$1' allows $2"  [ -z "$(outside_scope "$1" <<<"$2")" ]; }
forbids() { check "Scope '$1' forbids $2" [ -n "$(outside_scope "$1" <<<"$2")" ]; }
allows  'src/, tests/a.test.ts'              src/x/y.ts
allows  'src/, tests/a.test.ts'              tests/a.test.ts
forbids 'src/, tests/a.test.ts'              tests/b.test.ts
allows  'src'                                src/x.ts
forbids 'src'                                srcs/x.ts
forbids 'src/auth.ts'                        src/auth.tsx
forbids 'src/db'                             src/db-old/x.ts
forbids '.'                                  src/x.ts
forbids ''                                   src/x.ts
allows  'src/*.ts'                           src/new.ts
forbids 'src/*.ts'                           src/new.js
allows  'the header (`src/header.ts`).'      src/header.ts
allows  '"src/a.ts" and docs/.'              docs/x.md
allows  'app/(auth)/login/, app/[slug]/.'    'app/(auth)/login/page.tsx'
allows  'app/(auth)/login/, app/[slug]/.'    'app/[slug]/page.tsx'
forbids 'app/[slug]/'                        app/s/page.tsx
allows  '`my api/src/`, ./lib/'              'my api/src/a.py'
allows  '`my api/src/`, ./lib/'              lib/a.py
forbids 'src/. Do not touch src/db/.'        src/db/a.sql
allows  'src/. Do not touch src/db/.'        src/a.ts
forbids 'src/ (do NOT edit src/db/)'         src/db/a.sql
forbids 'src/ [don’t change src/db/]'        src/db/a.sql
forbids 'src/. Do not `src/db/`'             src/db/a.sql
forbids 'src/. Do not touch notes.md'        notes.md
allows  'src/'                               notes.md
allows  'docs/dont.md, src/do/not/a.ts'      src/do/not/a.ts
allows  'src/f1.txt. Do not touch any other files in src/.'  src/f1.txt
forbids 'src/f1.txt. Do not touch any other files in src/.'  src/f2.txt
allows  'src/db/new.sql, src/. Do not touch src/db/.'         src/db/new.sql
forbids 'src/db/new.sql, src/. Do not touch src/db/.'         src/db/a.sql
forbids 'src/, Makefile. Do not touch Makefile.'              Makefile
forbids 'src/a.sql, src/. Do not touch src/*.sql'             src/a.sql
forbids 'src/. Do not touch src/**/*.sql'                     src/a.sql
forbids 'src/. Do not touch src/**/*.sql'                     src/x/a.sql
allows  '**/*.ts'                                             a.ts
allows  'src/**/*.ts'                                         src/x/y/a.ts
