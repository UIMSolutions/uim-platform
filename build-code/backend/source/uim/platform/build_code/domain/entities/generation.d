/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// A Joule generation: a prompt in natural language turned into project
/// artifacts (CDS data model, service, sample data, Fiori annotations, an
/// event handler). The developer applies the result to the project or
/// discards it. Each plan has a daily quota of generations.
module uim.platform.build_code.domain.entities.generation;

import uim.platform.build_code;

mixin(ShowModule!());

@safe:

struct Generation {
  mixin TenantEntity!GenerationId;

  ProjectId projectId;
  GenerationType generationType = GenerationType.dataModel;
  string prompt;
  GenerationStatus status = GenerationStatus.completed;
  string artifact; /// file the result belongs to ("db/schema.cds")
  string result; /// generated text
  string entities; /// entity names found in the prompt (comma separated)
  long tokens; /// size of prompt and result (quota statistics)
  string model = "joule-sim";

  void validate() const {
    requireId(id.value, "generationId");
    requireId(projectId.value, "projectId");
    requireText(prompt, "prompt");
    requireMaxLength(prompt, 4000, "prompt");
    requireMaxLength(result, 64_000, "result");
  }
}

///
unittest {
  Generation g;
  g.id = GenerationId("g1");
  g.projectId = ProjectId("bookshop");
  assert(failsWith(BcdErrorKind.invalid, () { g.validate(); }), "prompt required");
  g.prompt = "Books with title and price";
  g.validate();
}
