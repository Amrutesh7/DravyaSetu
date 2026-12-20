# AI service API

Spring Boot calls `POST /ai/analyze` on the internal AI service. Web and mobile clients call the public backend.

## Request

Send `multipart/form-data` with one to eight repeated `images` file parts and an optional `request_id` form field. The backend normally supplies the request ID and limits public uploads to five images. The public API accepts repeated `image` parts and optional `plantPart` metadata. The AI route currently assigns its internal evidence type to `OTHER`.

The AI service screens image formats, sizes and decoded dimensions before inference. Refer to `ai-service/app/api/routes.py` and `ai-service/app/api/upload_limits.py` for the current limits.

## Response

The response is JSON conforming to [the shared AI schema](../../shared/contracts/ai-response.schema.json). It contains `request_id`, `model_version`, `image_quality`, `identification`, `alternatives`, `similar_species`, `explanation`, `multi_image` and `warnings`.

Identification status is `KNOWN` or `UNKNOWN`. An unknown result has a null plant ID. Confidence is in the range 0 to 1. The explanation contains `method` and a `heatmaps` array with a 1-based `image_index`, base64 `image_data` and `media_type` of `image/jpeg`.

The backend archives heatmaps when storage is enabled and returns signed URLs to clients. It also accepts legacy URL-based heatmaps for older AI deployments. The optional backend URL transport requires a different AI deployment that accepts JSON URLs. Use multipart transport with the current service.

## Errors

Invalid uploads are rejected before inference. Oversized requests receive HTTP 413. The public backend translates upstream service failures to `AI_SERVICE_UNAVAILABLE`.
