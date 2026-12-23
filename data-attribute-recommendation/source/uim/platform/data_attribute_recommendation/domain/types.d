/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*) 
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file. 
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
module uim.platform.data_attribute_recommendation.domain.types;

import uim.platform.data_attribute_recommendation;

mixin(ShowModule!());

@safe:
// --- Type aliases ---
alias DatasetId = StringId!"Dataset";
alias DataRecordId = StringId!"DataRecord";
alias ModelConfigurationId = StringId!"ModelConfiguration";
alias TrainingJobId = StringId!"TrainingJob";
alias DeploymentId = StringId!"Deployment";
alias InferenceRequestId = StringId!"InferenceRequest";
alias InferenceResultId = StringId!"InferenceResult";