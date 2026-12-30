# INFO: temporary. The deploy pipeline already created both prod aliases, so a
# plain create would fail. Remove this file once the migration has applied.
import {
  to = module.core_eu.module.lambda.aws_lambda_alias.prod
  id = "${var.layer_cleanup_function_name}/prod"
}

import {
  to = module.core_us.module.lambda.aws_lambda_alias.prod
  id = "${var.layer_cleanup_function_name}/prod"
}
