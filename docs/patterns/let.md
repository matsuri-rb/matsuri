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

## `super()` inside a let

The usual reach, when an inheriting definition needs one more entry:

```ruby
# Not this
Matsuri.define :pod, 'app-audited', inherits: 'app' do
  let(:containers) { super() + [audit_container] }
end
```

This is at least a code smell.

**The fact acquires a history.** A let is defined from other named
facts. `super() + [x]` defines it from the earlier version of itself.
Its value now depends on ancestry and on the order of the layers, and
knowing what renders means walking the chain and replaying each patch.

**Assembly is no longer in one place.** The parent built the structure
and the child rebuilds it. Every further layer is one more assembly
site.

**The addition has no name.** It is an expression inside an override.
Nothing else can read it, override it or test it.

**The child depends on the parent's interior.** The parent did not
offer that let as a place to extend. The child relies on its present
shape, order and type. When the parent changes how it builds the
value, the child breaks, or keeps rendering something plausible.

**Conditions do not carry.** The parent's `maybe` covered the parent's
entries. What the child appends sits outside it.

**It only composes by appending.** Anything else is surgery on the
parent's result, `super().reject { ... }`. There it stops being a smell
and is the anti-pattern: exclusion written as a special case, against a
structure whose contents the child has to guess.

The repair is the same each time. The parent names the hole, a fragment
let whose default is the identity, and assembles once. The child
overrides the hole:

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

## The test

Read the let's name as a sentence about the definition. If the sentence
is true whatever the flags say, it is a fact, and it belongs in a let.
If it is true only under a condition, the condition belongs with the
entry, at the assembly.
