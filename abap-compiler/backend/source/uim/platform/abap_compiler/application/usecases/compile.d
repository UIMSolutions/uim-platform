/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// The compiler (ICompile): runs the pipeline (lexer → parser → semantic
/// analysis → code generation) over a program of the repository or ad-hoc
/// source and stores the run as a compilation job. A program compiled from
/// its stored source takes over the outcome (compile state, error and
/// warning counts). Every run counts against the daily compilations of the
/// tenant's plan and is audited (compile.succeeded / compile.failed).
module uim.platform.abap_compiler.application.usecases.compile;

import std.uni : toUpper;
import uim.platform.abap_compiler;

mixin(ShowModule!());

@safe:

class CompileUseCase : AbapInteractor, ICompile {
  protected CompilerPipeline pipeline;

  this(AbapRepositories repos, IClock clock, IAuditTrail audit, IAbapUnitOfWork unitOfWork, AbapPolicy policy) {
    super(repos, clock, audit, unitOfWork, policy);
  }

  CompilationJob compile(CompileRequest r) {
    r.caller.require(compileScope);
    auto quota = tenantQuotaOf(r.tenantId);
    if (TenantQuota.exceeded(quota.compilationsPerDay, repos.jobs.countSince(r.tenantId, plusDays(now, -1))))
      throw AbapException.ruleViolation("rule.quotaCompilations", r.tenantId.value, quota.compilationsPerDay.to!string);

    AbapProgram program;
    auto programId = r.programId.strip;
    if (programId.length)
      program = required(repos.programs.findById(r.tenantId, AbapProgramId(programId)), "program", programId);
    auto source = r.sourceCode.replace("\r\n", "\n");
    auto fromRepository = !program.isNull && source.length == 0;
    if (fromRepository)
      source = program.sourceCode;
    if (program.isNull && source.strip.length == 0)
      throw AbapException.invalid("error.noSource");
    if (source.length > maxSourceBytes)
      throw AbapException.invalid("error.tooLarge", "@field.sourceCode", maxSourceBytes.to!string);

    CompilationJob job;
    stampCreated!(CompilationJob, CompilationJobId)(job, r.tenantId, r.caller.user, newResourceId(), nextTime);
    job.checkOnly = r.checkOnly;
    if (!program.isNull) {
      job.programId = program.id;
      job.programName = program.name;
      job.programType = program.programType;
    } else {
      job.programName = r.programName.strip.length ? r.programName.strip.toUpper : "";
      job.programType = parseDomainEnumOr!ProgramType(r.programType, ProgramType.report, "programType");
    }
    if (!fromRepository)
      job.sourceCode = source;
    job.startedAt = job.createdAt.toStdTime;
    job.status = CompilationStatus.running;

    auto outcome = pipeline.run(source, job.programType, job.programName, r.checkOnly);
    job.complete(outcome, now);
    batch(() {
      repos.jobs.save(job);
      if (fromRepository && !r.checkOnly) {
        program.recordCompilation(job.id.value, outcome.success, outcome.errors, outcome.warnings, job.finishedAt);
        repos.programs.save(program);
      }
    });
    emit(outcome.success ? "compile.succeeded" : "compile.failed", r.tenantId, r.caller.user,
      program.isNull ? job.id.value : program.id.value, Json([
        "job": Json(job.id.value), "errors": Json(outcome.errors), "warnings": Json(outcome.warnings),
        "checkOnly": Json(r.checkOnly)
      ]));
    return job;
  }
}
