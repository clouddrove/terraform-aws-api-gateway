####----------------------------------------------------------------------------------
## PROVIDER
####----------------------------------------------------------------------------------
provider "aws" {
  region = local.region
}

####----------------------------------------------------------------------------------
## LOCALS
####----------------------------------------------------------------------------------

locals {
  name        = "api"
  environment = "test"
  region      = "ca-central-1"
}

####----------------------------------------------------------------------------------
## LAMBDA
####----------------------------------------------------------------------------------
module "lambda" {
  source  = "clouddrove/lambda/aws"
  version = "1.3.1"

  name                           = local.name
  environment                    = local.environment
  enable                         = true
  timeout                        = 60
  reserved_concurrent_executions = -1
  filename                       = "../lambda_packages/index.zip"
  handler                        = "index.lambda_handler"
  runtime                        = "python3.12"
  iam_actions = [
    "logs:CreateLogStream",
    "logs:CreateLogGroup",
    "logs:PutLogEvents"
  ]
  names = [
    "python_layer"
  ]
  compatible_runtimes = [
    ["python3.12"]
  ]
  statement_ids = [
    "AllowExecutionFromApiGateway"
  ]
  actions = [
    "lambda:InvokeFunction"
  ]
  principals = [
    "apigateway.amazonaws.com"
  ]
  variables = {
    foo = "bar"
  }
}


####----------------------------------------------------------------------------------
## REST API
####----------------------------------------------------------------------------------

module "rest_api" {
  source = "../../../"

  name                               = "${local.name}-rest-api"
  environment                        = local.environment
  create_rest_api                    = true
  create_api_domain_name_enabled     = false
  apigatewayv2_api_mapping_enabled   = false
  create_rest_api_gateway_authorizer = false
  rest_api_description               = "REST API for ${module.lambda.name} lambda function"
  rest_api_endpoint_type             = "REGIONAL"
  ip_address_type                    = "dualstack"
  integration_uri                    = module.lambda.invoke_arn
  rest_api_stage_name                = "default"
  api_resources = {
    users = {
      path_part             = "users"
      http_method           = "ANY"
      uri                   = module.lambda.invoke_arn
      request_validator_key = "params"
    },
    cards = {
      path_part   = "cards"
      http_method = "ANY"
      uri         = module.lambda.invoke_arn
    }
  }

  request_validators = {
    params = {
      name                        = "validate-params"
      validate_request_body       = false
      validate_request_parameters = true
    }
  }

  gateway_responses = {
    DEFAULT_4XX = {
      response_parameters = {
        "gatewayresponse.header.Access-Control-Allow-Origin" = "'*'"
      }
    }
  }

  rest_api_method_settings = {
    metrics_enabled        = true
    throttling_burst_limit = 50
    throttling_rate_limit  = 100
  }

  create_usage_plan = true
  usage_plan_throttle_settings = {
    burst_limit = 50
    rate_limit  = 100
  }
  api_keys = {
    test = {
      enabled = true
    }
  }

  #---access log----
  enable_access_logs = false
  retention_in_days  = 7
}






