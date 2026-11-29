# Lets Are Facts

This is a pattern for writing `let()` in definitions. A let is memoized:
it is evaluated once and answers the same from then on. That makes it a
fact about the definition, and the rest follows from treating it as
one.

## The shape

State each fact in its own let, without conditions on whether it
applies. Assemble a structure from those facts in one place. Where an
entry is there only some of the time, attach the condition to the entry
with `maybe`, and fold the absent ones away.

```ruby
Matsuri.define :pod, 'app' do
  let(:metrics?) { options.fetch(:metrics, false) }
  let(:tls?)     { options.fetch(:tls, false) }

  let(:containers) do
    [
      app_container,
      maybe(metrics?) { metrics_container },
      maybe(tls?)     { tls_proxy_container },
    ].compact
  end

  let(:app_container)       { { name: 'app',       image: app_image } }
  let(:metrics_container)   { { name: 'metrics',   image: metrics_image } }
  let(:tls_proxy_container) { { name: 'tls-proxy', image: tls_proxy_image } }
end
```

`maybe(cond) { value }` answers the value or `nil`. `nil` is the
identity, and `.compact` is the fold. The same shape holds for maps
(`.compact`, or a merge that skips `nil`) and for env fragments.

## What the shape buys

**The assembly is the whole shape.** Every entry that can ever render is
visible in the one literal, in render order. Checking a render against
its definition is reading down a list.

**Each entry reasons alone.** An entry is a value or nothing, with its
own condition on its own line. Adding one cannot change what another
does. A definition with five flags has five conditions to read, not
thirty-two paths to walk.

**The condition is a fact too.** `metrics?` is a let, so an inheriting
definition or a test changes the fact and never touches the list.

**Presence is stated positively.** A flag says when a thing is there.
Absence is what is left over; it has no code of its own.

## The order lets are written in

A let is resolved by name when it is read, so a definition works with
its lets in any order. The order is for the reader. Write the let that
states a structure first, and the lets it reads below it:

```ruby
Matsuri.define :pod, 'app' do
  let(:container) { { name: 'app', image: image, env: env, ports: ports } }

  let(:image) { "#{image_repo}:#{image_tag}" }
  let(:env)   { { 'PORT' => port.to_s } }
  let(:ports) { [{ containerPort: port }] }

  let(:image_repo) { 'registry.example.com/app' }
  let(:image_tag)  { '1.4.2' }
  let(:port)       { 8080 }
end
```

A reader meets what the definition says before how each part of it is
made, and reads down only as far as the question needs. The terms of a
let are always found below it, never above. It is the same direction as
checking a render: from the structure down to the values in it.

Flags, and the facts a definition is handed from outside, come before
all of it, as in the first example: the rest is read against them.

## A conditional inside a let

Compare:

```ruby
# Not this
let(:sidecars) do
  next [] unless metrics?

  [metrics_container, metrics_exporter_container]
end

let(:containers) { [app_container, *sidecars] }
```

The name `sidecars` claims to say what the sidecars are. The value
answers a different question: what the sidecars are, unless metrics are
off, in which case there are none. Memoized, that is a standing fact,
and with the flag off it is false. The sidecars still exist as a
notion. They are only not admitted here.

Two facts were fused: what the sidecars are, and whether metrics are
on. The rule that combines them, "a sidecar is included when metrics
are on", is a fact about neither. It belongs where the structure is
assembled. A conditional inside a let is a rule under a fact's name.

It also hides the decision from every reader of the let. Whoever uses
`sidecars` inherits the flag without seeing it, and the let can no
longer answer any other question, such as which sidecars this pod
knows about.

This is about a let that decides whether a structure is present. A let
that chooses one scalar's value is still one fact
(`let(:log_level) { debug? ? 'debug' : 'info' }`), as is a scalar that
is honestly sometimes absent ([Flag Maps](flags.md)). When a whole
fragment is optional and is easier to state away from the assembly, say
so in its name:

```ruby
let(:maybe_metrics_env) { maybe(metrics?) { { 'METRICS_PORT' => '9090' } } }
```

## Merging

A let with a conditional inside returns a plain value. After it has
returned, an empty list from "disabled" looks the same as an empty list
from "none". Whatever merges with it then has three choices, all poor:

1. Re-state the guard. The condition now lives in two places that must
   agree.
2. Merge without it. With the flag off the result is `[] + [extra]`:
   the extra entry renders while its group is disabled. The condition
   covered the original entries and did not extend to what was merged
   in.
3. Distribute the merge over the branches by hand, at every merge
   site. That is lifting the conditional out of the let after all.

The conditional form is not closed under merge. Merge two such lets
and the conditions nest, and grouping starts to matter.

A `maybe` fragment is already an element of the monoid: a value or the
identity, carrying its own condition. The fold needs to know about no
flag. Fragments from a base definition, an inheriting definition and a
mixin merge in any grouping, and each keeps its own condition.

## One fact, read in several places

A definition is built by folding, one let at a time. Each let folds
its own terms into a value. The let above it folds those values. The
last fold is the manifest, and nothing is a manifest until then.

For folds to nest, a let with nothing left to say has to answer the
identity of the fold above it. `.compact` alone does not: a map whose
terms were all `nil` answers `{}`, and the enclosing `.compact` keeps
it. `present_or_nil` is the lens that closes the gap. It answers the
value, or `nil` when the value is `nil` or an empty collection:

```ruby
let(:spec) { { containers: containers, securityContext: present_or_nil(security_context) }.compact }

let(:security_context) { { runAsUser: run_as_user, fsGroup: fs_group }.compact }
```

`security_context` is what the definition knows: possibly nothing, and
then an empty map, which other lets can still merge into or ask about.
At the assembly it is taken as a value or the identity. Like `maybe`,
`present_or_nil` sits on the entry it governs, and a function that
builds a shared structure can embed it. Strings and `false` are values
and pass through.

A presenter can also drop empty values. That is a different act; see
[Lets and presenters](#lets-and-presenters).

Reading a fact through a lens is the general form. A let is a name,
and a name can be read from anywhere: by another let in the same
definition, and by another definition. State a fact once, where it
belongs, and let every use read it through its own lens. When a lens
is itself a fact worth reading, it is a let.

```ruby
Matsuri.define :pod, 'web' do
  let(:labels) { { 'app' => 'web', 'component' => 'frontend', 'team' => 'storefront' } }
end

Matsuri.define :deployment, 'web' do
  let(:pod_name)     { 'web' }
  let(:match_labels) { pod_labels.slice('app', 'component') }
end

Matsuri.define :service, 'web' do
  let(:selector) { deployment('web').match_labels }
end
```

The pod states its labels. The deployment embeds the pod, so
`pod_labels` is already its lens on them, and `match_labels` is a
second lens: the part of those labels the deployment selects on. A pod
often carries more labels than a selector needs. The service reads the
deployment's fact whole, because it routes to the pods the deployment
selects.

Each reader's let is a lens on a fact stated elsewhere. `selector` is
the deployment's match labels, seen as a service needs them.

**What this buys.** The three resources cannot disagree. A label
value changed on the pod reaches the deployment's selector and the
service's selector with it. The other way to write this is the same
literal in three files, and those drift apart one edit at a time.

## Lets and presenters

Both decide what reaches the server, and both can leave something out.
They are different acts, by different parties, in different languages.

| | A let's fold | A [presenter](../presenters.md) |
| --- | --- | --- |
| Works on | one let's own terms | the whole rendered manifest |
| Runs | during generation, before any manifest exists | after generation, at delivery |
| Sees | names: other lets, options, flags | paths and values |
| Written in | all of Ruby: inheritance, mixins, override by name | the manifest transforms |
| Varies with | the definition's facts | the scenario (`:on_create`, `:on_apply`) |
| Declared by | the definition | a resource or a stack, with `present` |
| Says | what the definition states | how a finished manifest is delivered |

To put it another way, presenters compose as `Manifest -> Manifest`
steps, while lets fold individual values that are then assembled into
a `Manifest`.

**The reason does not cross.** Once a manifest is rendered, the names
are gone. An entry left out because a flag was off looks the same as
one nobody wrote. So a decision that rests on a fact of the definition
belongs in the definition, with `maybe` on the entry. A presenter that
needed a definition's flag would be part of that definition, written
in the wrong place. 

**The finished manifest is not available earlier.** A let folds its own
terms and cannot see the whole. A decision that needs the whole
manifest, that applies to every member of a stack, or that differs
between create and apply belongs to a presenter.

**`present_or_nil` and [Prune Empty](../presenters.md#prune-empty)
look alike and are not the same act.** They use the same test for
empty on purpose, and share no code. `present_or_nil` is a let
finishing its own fold: nothing left, so it answers the identity.
Prune Empty is a statement about delivery: under server-side apply an
empty collection is an ownership claim, so the pipeline declares in
the server's stored form, with exceptions for paths where empty is an
assertion. Either can change without the other.

A definition that folds its own empties renders the same through any
pipeline, or through none.

## Anti-patterns

An anti-pattern here is the violation of a constraint, and its cost is
exact: a property the constraint induced no longer holds. Each one
below names the constraint it breaks and the properties that go with
it.

Both break the same constraint: **a let is defined only from other
named facts.** That restriction is where a definition's openness comes
from. Every fact has a name, a name is resolved late, and so an
inheriting definition, a mixin or a test can replace any fact and have
everything built on it follow.

### `super()` inside a let

The usual reach, when an inheriting definition needs one more entry:

```ruby
# Not this
Matsuri.define :pod, 'app-audited', inherits: 'app' do
  let(:containers) { super() + [audit_container] }
end
```

**The constraint it breaks.** `super() + [x]` defines the let from the
earlier version of itself. That earlier version is not a named fact of
this definition. It is whatever the ancestry holds at that name.

**The properties lost.**

- *The assembly is the whole shape.* The parent built the structure
  and the child rebuilds it. Every further layer is one more assembly
  site, and knowing what renders means walking the chain and replaying
  each patch.
- *A fact has no history.* The value now depends on ancestry and on
  the order of the layers.
- *Every fact has a name.* The addition is an expression inside an
  override. Nothing else can read it, replace it or test it.
- *Each entry carries its own condition.* The parent's `maybe` covered
  the parent's entries. What the child appends sits outside it.
- *The parent can change how it builds a value.* The parent did not
  offer that let as a place to extend. The child relies on its present
  shape, order and type. When the parent changes, the child breaks, or
  keeps rendering something plausible.

It also composes only by appending. Anything else is surgery on the
parent's result, `super().reject { ... }`: exclusion written as a
special case, against a structure whose contents the child has to
guess.

**The repair.** The parent names the hole, a fragment let whose default
is the identity, and assembles once. The child overrides the hole:

```ruby
Matsuri.define :pod, 'app' do
  let(:containers) { [app_container, maybe(metrics?) { metrics_container }, *extra_containers].compact }

  let(:extra_containers) { [] }
end

Matsuri.define :pod, 'app-audited', inherits: 'app' do
  let(:extra_containers) { [audit_container] }
end
```

Overriding a let replaces a fact. `super()` edits one.

### A local variable inside a let

The usual reach, when a value is built in one step and used in the
next:

```ruby
# Not this
let(:image) do
  repository = "#{registry}/#{image_name}"
  "#{repository}:#{image_tag}"
end
```

**The constraint it breaks.** `repository` is a fact with no name. The
let is defined from something that is not a let.

**The properties lost.**

- *Any fact can be replaced.* A let is resolved by name, late. A local
  is bound where it is written, and nothing outside the block can
  reach it. The intermediate fact is closed to inheritance, to mixins
  and to tests.
- *One vocabulary for the whole definition.* Any let can read any
  other. The local can be read by one block, so the next let that
  needs the repository builds it again.
- *One let, one sentence.* A variable means the block has steps: build
  this, then use it. The let has an interior, and its name covers two
  facts.

**The repair.** Wanting a variable is the sign that there are two lets.
The first states the input. The second is a lens on it: the same fact,
seen as one use needs it. A fact can have several lenses, and each is
a let.

```ruby
let(:image_repository) { "#{registry}/#{image_name}" }
let(:image)            { "#{image_repository}:#{image_tag}" }
```

Both have names. An inheriting definition replaces `image_repository`
and `image` follows. Another let reads the repository without the tag.
A test reads either.

A block parameter is not a local in this sense
(`names.map { |name| extension(name) }`): it names an element being
visited, not a fact about the definition. When entries share a
structure, give the structure a function and map over the names, as
`extension` does here, so the block stays one call.

## The test

Read the let's name as a sentence about the definition. If the sentence
is true whatever the flags say, it is a fact, and it belongs in a let.
If it is true only under a condition, the condition belongs with the
entry, at the assembly.
