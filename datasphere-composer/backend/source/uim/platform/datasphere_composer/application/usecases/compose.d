/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// The composition (ICompose) and its result, the customer profiles
/// (IProfiles). A run checks the configuration, maps the records of the
/// included data products, matches and merges them by the unification
/// rules and replaces the profiles. A failed check makes a failed run and
/// leaves the profiles alone.
module uim.platform.datasphere_composer.application.usecases.compose;

import uim.platform.datasphere_composer;

mixin(ShowModule!());

@safe:

class ComposeUseCase : ComposerInteractor, ICompose {
  this(ComposerRepositories repos, IClock clock, IAuditTrail audit, IComposerUnitOfWork unitOfWork, ComposerPolicy policy) {
    super(repos, clock, audit, unitOfWork, policy);
  }

  protected CompositionInput inputOf(TenantId t, string[] dataProductIds) {
    CompositionInput i;
    i.providers = repos.providers.findAll(t);
    i.products = repos.products.findAll(t);
    i.configs = repos.configs.findAll(t);
    i.mappings = repos.mappings.findAll(t);
    i.rules = repos.rules.findAll(t);
    i.selectedProductIds = cleanList(dataProductIds);
    i.recordCounts = repos.records.countsByProduct(t);
    return i;
  }

  Finding[] check(TenantId t, string[] dataProductIds, const Caller caller) {
    caller.require(readScope);
    return planComposition(inputOf(t, dataProductIds)).findings;
  }

  CompositionRun start(StartRunRequest r) @trusted {
    r.caller.require(composeScope);
    auto t = r.tenantId;
    auto q = tenantQuotaOf(t);
    if (TenantQuota.exceeded(q.runsPerDay, repos.runs.countSince(t, plusDays(now, -1))))
      throw ComposerException.ruleViolation("rule.quotaRuns", t.value, q.runsPerDay.to!string);
    requireMaxLength(r.name, maxNameLength, "name");
    requireMaxLength(r.description, maxDescriptionLength, "description");

    auto started = MonoTime.currTime;
    auto at = nextTime;
    CompositionRun run;
    stampCreated!(CompositionRun, CompositionRunId)(run, t, r.caller.user, newResourceId(), at);
    run.name = r.name.strip.length ? r.name.strip : "Run " ~ isoTimeText(at);
    run.description = r.description.strip;
    run.startedAt = at;

    auto plan = planComposition(inputOf(t, r.dataProductIds));
    run.findings = plan.findings;
    run.errors = countOf(plan.findings, FindingSeverity.error);
    run.warnings = countOf(plan.findings, FindingSeverity.warning);
    run.dataProductIds = plan.products.map!(p => p.id.value).array;
    run.ruleIds = plan.rules.map!(x => x.id.value).array;
    run.runLog ~= format("check: %d products, %d rules, %d errors, %d warnings", plan.products.length, plan.rules.length,
      run.errors, run.warnings);

    CustomerProfile[] profiles;
    if (plan.runnable) {
      MappedRecord[] mapped;
      foreach (p; plan.products) {
        auto c = plan.configOf[p.id.value];
        auto mappings = plan.mappingsOf.get(c.id.value, null);
        auto records = repos.records.findByReference(t, "dataProductId", p.id.value);
        foreach (rec; records)
          mapped ~= mapRecord(rec, c, mappings);
        run.runLog ~= format("%s: %d records, quality %s, %d mappings", p.name, records.length,
          cast(string) c.qualityRank, mappings.length);
      }
      auto result = unify(mapped, plan.rules);
      run.totalInputRecords = result.totalInputRecords;
      run.processedRecords = result.processedRecords;
      run.failedRecords = result.failedRecords;
      run.createdProfiles = cast(int) result.profiles.length;
      run.mergedProfiles = result.mergedProfiles;
      run.matches = result.matches;
      run.preventedMerges = result.preventedMerges;
      run.runLog ~= result.log;
      profiles = result.profiles;
      foreach (ref p; profiles) {
        auto id = p.id.value;
        stampCreated!(CustomerProfile, CustomerProfileId)(p, t, r.caller.user, id, at);
        p.runId = run.id.value;
      }
      run.status = RunStatus.completed;
    } else
      run.status = RunStatus.failed;
    run.finishedAt = now;
    run.durationMicros = (MonoTime.currTime - started).total!"usecs";

    batch(() {
      if (run.succeeded) {
        repos.profiles.removeAll(t);
        foreach (p; profiles)
          repos.profiles.save(p);
      }
      repos.runs.save(run);
    });
    emit(run.succeeded ? "run.completed" : "run.failed", t, r.caller.user, run.id.value, Json([
        "name": Json(run.name), "records": Json(run.totalInputRecords), "profiles": Json(run.createdProfiles),
        "merged": Json(run.mergedProfiles), "errors": Json(run.errors), "warnings": Json(run.warnings)
      ]));
    return run;
  }

  CompositionRun get(TenantId t, CompositionRunId id, const Caller caller) {
    caller.require(readScope);
    return repos.runs.findById(t, id).required("run", id.value);
  }

  CompositionRun[] list(TenantId t, const Caller caller) {
    caller.require(readScope);
    auto runs = repos.runs.findAll(t);
    runs.sort!((a, b) => a.startedAt != b.startedAt ? a.startedAt > b.startedAt : a.id.value > b.id.value);
    return runs;
  }

  void remove(TenantId t, CompositionRunId id, const Caller caller) {
    caller.require(configureScope);
    auto run = get(t, id, caller);
    repos.runs.removeById(t, id);
    emit("run.deleted", t, caller.user, id.value, Json(["name": Json(run.name)]));
  }
}

class ProfilesUseCase : ComposerInteractor, IProfiles {
  this(ComposerRepositories repos, IClock clock, IAuditTrail audit, IComposerUnitOfWork unitOfWork, ComposerPolicy policy) {
    super(repos, clock, audit, unitOfWork, policy);
  }

  CustomerProfile get(TenantId t, CustomerProfileId id, const Caller caller) {
    caller.require(readScope);
    return repos.profiles.findById(t, id).required("profile", id.value);
  }

  CustomerProfile[] list(TenantId t, const Caller caller) {
    caller.require(readScope);
    return repos.profiles.findAll(t);
  }

  void remove(TenantId t, CustomerProfileId id, const Caller caller) {
    caller.require(configureScope);
    auto p = get(t, id, caller);
    repos.profiles.removeById(t, id);
    emit("profile.deleted", t, caller.user, id.value, Json(["name": Json(p.name)]));
  }
}
