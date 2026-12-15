mock_provider "aws" {}

variables {
}

run "validate_module" {
  command = plan

  assert {
    condition     = length(aws_cognito_user_pool.default) == 0
    error_message = "Cognito user pool should not be created when create_http_api is false."
  }
}

run "private_rest_api_default_ip_type" {
  command = plan

  variables {
    name                               = "test-private"
    environment                        = "test"
    create_rest_api                    = true
    rest_api_endpoint_type             = "PRIVATE"
    vpc_id                             = "vpc-12345678"
    subnet_ids                         = ["subnet-12345678"]
    security_group_ids                 = ["sg-12345678"]
    enable_access_logs                 = false
    create_kms_key                     = false
    create_api_domain_name_enabled     = false
    create_rest_api_gateway_authorizer = false
  }

  assert {
    condition     = tolist(aws_api_gateway_rest_api.rest_api[0].endpoint_configuration)[0].ip_address_type == "dualstack"
    error_message = "PRIVATE REST APIs must default ip_address_type to dualstack."
  }
}

run "usage_plan_with_stage_disabled" {
  command = plan

  variables {
    name                               = "test-usage-plan"
    environment                        = "test"
    create_rest_api                    = true
    create_rest_api_gateway_stage      = false
    create_usage_plan                  = true
    enable_access_logs                 = false
    create_kms_key                     = false
    create_api_domain_name_enabled     = false
    create_rest_api_gateway_authorizer = false
    api_keys = {
      primary = {
        enabled = true
      }
    }
  }

  assert {
    condition     = length(aws_api_gateway_usage_plan.default) == 0
    error_message = "Usage plan must not be created when create_rest_api_gateway_stage is false."
  }
}

run "http_api_cognito_enabled" {
  command = plan

  variables {
    name                              = "test-http-on"
    environment                       = "test"
    create_http_api                   = true
    create_default_cognito_authorizer = true
    create_api_domain_name_enabled    = false
    apigatewayv2_api_mapping_enabled  = false
    create_kms_key                    = false
  }

  assert {
    condition     = length(aws_cognito_user_pool.default) == 1 && length(aws_apigatewayv2_authorizer.some_authorizer) == 1
    error_message = "Cognito user pool and default authorizer should be created when create_default_cognito_authorizer is true."
  }
}

run "http_api_cognito_disabled" {
  command = plan

  variables {
    name                              = "test-http-off"
    environment                       = "test"
    create_http_api                   = true
    create_default_cognito_authorizer = false
    create_api_domain_name_enabled    = false
    apigatewayv2_api_mapping_enabled  = false
    create_kms_key                    = false
    integrations = {
      "GET /items" = {
        integration_uri        = "arn:aws:lambda:ca-central-1:123456789012:function:fn"
        payload_format_version = "2.0"
        tls_config = {
          server_name_to_verify = "api.example.com"
        }
      }
      "POST /items" = {
        integration_uri        = "arn:aws:lambda:ca-central-1:123456789012:function:fn"
        payload_format_version = "2.0"
      }
    }
  }

  assert {
    condition     = length(aws_cognito_user_pool.default) == 0 && length(aws_apigatewayv2_authorizer.some_authorizer) == 0
    error_message = "Cognito user pool and default authorizer should not be created when create_default_cognito_authorizer is false."
  }
}

run "typed_rest_overrides_and_security_policy" {
  command = plan

  variables {
    name                               = "test-rest-typed"
    environment                        = "test"
    create_rest_api                    = true
    rest_api_endpoint_type             = "REGIONAL"
    rest_api_security_policy           = "SecurityPolicy_TLS13_2025_EDGE"
    rest_api_endpoint_access_mode      = "STRICT"
    enable_access_logs                 = false
    create_kms_key                     = false
    create_api_domain_name_enabled     = false
    create_rest_api_gateway_authorizer = false
    request_validators = {
      params = {
        validate_request_parameters = true
      }
    }
    api_resources = {
      users = {
        path_part             = "users"
        http_method           = "ANY"
        uri                   = "arn:aws:apigateway:ca-central-1:lambda:path/2015-03-31/functions/arn:aws:lambda:ca-central-1:123456789012:function:fn/invocations"
        request_validator_key = "params"
      }
      cards = {
        path_part   = "cards"
        http_method = "GET"
        uri         = "arn:aws:apigateway:ca-central-1:lambda:path/2015-03-31/functions/arn:aws:lambda:ca-central-1:123456789012:function:fn/invocations"
        method_request_parameters = {
          "method.request.querystring.id" = true
        }
      }
    }
  }

  assert {
    condition     = aws_api_gateway_rest_api.rest_api[0].endpoint_access_mode == "STRICT"
    error_message = "rest_api_endpoint_access_mode should be wired to aws_api_gateway_rest_api."
  }
}
