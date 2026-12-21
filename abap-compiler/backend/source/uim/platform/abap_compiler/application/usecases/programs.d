/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// The program repository (IManagePrograms): create, change, read, list
/// and delete ABAP programs.
///
///   names     unique per tenant (case insensitive), stored in upper case
///   quota     programs of the tenant's plan
///   source    a changed source resets the compile state
///   delete    removes the compilation jobs of the program, too
module uim.platform.abap_compiler.application.usecases.programs;

import std.uni : toUpper;
import uim.platform.abap_compiler;

mixin(ShowModule!());

@safe:

class ManageProgramsUseCase : ResourceInteractor!(AbapProgram, AbapProgramId, ProgramInput), IManagePrograms {
  this(AbapRepositories repos, IClock clock, IAuditTrail audit, IAbapUnitOfWork unitOfWork, AbapPolicy policy) {
    super(repos, clock, audit, unitOfWork, policy);
  }

  protected override IAbapRepository!(AbapProgram, AbapProgramId) store() {
    return repos.programs;
  }

  protected override string term() {
    return "program";
  }

  protected override string eventPrefix() {
    return "program";
  }

  protected override string writeScope() {
    return developScope;
  }

  protected override ProgramInput toInput(const AbapProgram e) {
    return ProgramInput(e.name, e.title, cast(string) e.programType, e.language, e.packageName, e.sourceCode);
  }

  protected override void fromInput(TenantId t, ref AbapProgram e, ProgramInput i, bool creating, const Caller caller) {
    auto source = i.sourceCode.replace("\r\n", "\n");
    if (!creating && source != e.sourceCode)
      e.sourceChanged();
    e.name = i.name.strip.toUpper;
    e.title = i.title.strip;
    e.programType = parseDomainEnumOr!ProgramType(i.programType, ProgramType.report, "programType");
    e.language = i.language.strip.length ? i.language.strip.toUpper : "EN";
    e.packageName = i.packageName.strip.length ? i.packageName.strip.toUpper : "$TMP";
    e.sourceCode = source;
  }

  protected override void beforeSave(TenantId t, ref AbapProgram e, bool creating, const string[] changed,
    const Caller caller) {
    auto other = repos.programs.findByName(t, e.name);
    if (!other.isNull && other.id != e.id)
      throw AbapException.conflict("rule.programNameExists", e.name);
    if (creating) {
      auto quota = tenantQuotaOf(t);
      if (TenantQuota.exceeded(quota.programs, repos.programs.countAll(t)))
        throw AbapException.ruleViolation("rule.quotaPrograms", t.value, quota.programs.to!string);
    }
  }

  protected override Json beforeRemove(TenantId t, const AbapProgram e, const Caller caller) {
    auto jobs = repos.jobs.removeByReference(t, "programId", e.id.value);
    return Json(["name": Json(e.name), "jobs": Json(jobs)]);
  }
}
