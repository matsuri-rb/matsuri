# Known Issues

## CronJob templates inherit Pod's restartPolicy default

Pod defaults `restart_policy` to `Always`, and nothing in the CronJob
chain overrides it. Kubernetes rejects `Always` in Job pod templates
(`OnFailure` or `Never` are the lawful values), so a cron job built
through the pod template emits a template the API server refuses unless
the pod definition declares its own policy:

```ruby
Matsuri.define :pod, 'report' do
  let(:restart_policy) { 'OnFailure' }
end
```

The fixture pod `report` models this. Whether CronJob should own a
Job-lawful default for its template, rather than inheriting Pod's, is an
open design question — deferred.

## A stranded seed owner is not recovered

TODO, planned. Background: [An Interrupted First
Converge](ssa.md#an-interrupted-first-converge).

**Today.** The seeding protocol (create as `<field_manager>-seed`,
declared apply, cede) runs only when the object does not exist. A
converge that dies after the create and before the cede leaves the seed
owner's managedFields entry in place, and no later converge removes it:
the object exists, so delivery takes the ordinary server-side apply.

That apply succeeds for as long as the declared values equal the stored
ones, because equal values are co-owned. The object looks converged.
The first converge that changes a declared value then conflicts with
the seed owner, possibly long after the run that stranded it. The only
recovery is by hand: delete the object and reconverge, or remove the
seed owner's entry.

**The idea.** Delivery could finish the handover itself. When a
server-side member exists and still carries a `<field_manager>-seed`
entry, the apply path could run the cede that the interrupted converge
never reached, so the stranding heals on the next converge.

**Open questions.**

- Cede before the apply or after it. Before, the changed values apply
  without a conflict, and the seeded fields the declaration omits are
  unowned for a moment. After, an apply that conflicts never reaches
  the cede, which is the case that needs recovering.
- Whether a stranded seed owner should be reported when it is found,
  and by which commands (`converge`, `diff`, `status`).
- Whether the cede belongs to the apply path, or to a separate step a
  stack runs over its server-side members.
