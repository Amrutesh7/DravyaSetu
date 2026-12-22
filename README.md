# DravyaSetu AI Service

> **Person 1 — AI/ML & Computer Vision Module**
> Ayurvedic Medicinal Plant Identification API built with **EfficientNetV2-S**, **FastAPI**, **multi-image evidence fusion**, and **Grad-CAM** explainability.

---

## Live Endpoints

| Environment | URL |
|-------------|-----|
| **Production (Modal)** | https://a760-st--dravyasetu-ai-fastapi-app.us-east.modal.run/docs |
| **Local Development** | http://127.0.0.1:8000/docs |

> **Note:** `modal_app.py` is referenced by the live deployment above, but it is **not** currently tracked in the `feature/person1-ai` branch.

---

## 1. Project Overview

**DravyaSetu** is a medicinal plant identification and intelligence platform. This branch (`feature/person1-ai`) contains the **Person 1 AI/Computer Vision service** (`ai-service/`), which exposes a FastAPI microservice for identifying **34 Ayurvedic medicinal plant classes** from single or multiple plant photographs.

The service is designed to sit behind the Person 2 Spring Boot backend (`backend/`) and return a strict, schema-validated JSON response containing:

- Image quality screening results
- Plant identification status (`KNOWN` or `UNKNOWN`) mapped to stable shared IDs (`PLANT_001`–`PLANT_034`)
- Confidence score and top candidate alternatives
- Grad-CAM visual explanations encoded as Base64 JPEGs
- Multi-image fusion metadata and human-readable warnings

> **Evaluation Status Notice:** Although the current `EfficientNetV2-S` checkpoint achieved **98.37%** accuracy on a held-out 612-image test split (`ai-service/artifacts/evaluation/evaluation_summary.json`), **prediction errors have been reported on real-world user photographs**. The model is **not** fully production-validated; expanded real-world evaluation, confidence calibration, and embedding-based unknown detection remain pending.

---

## 2. AI Service Responsibilities

Within the DravyaSetu architecture, the AI service owns:

- **Dataset preparation & auditing:** class organization, SHA-256 exact duplicate checks, perceptual-hash (`pHash`) cross-class conflict audits, quarantine scripts, and held-out split evaluation.
- **Image validation & quality screening:** streaming request-body size limits, format verification, pixel limits, EXIF orientation correction, RGB normalization, and blur/brightness/resolution/aspect-ratio checks.
- **Plant classification & confidence scoring:** `EfficientNetV2-S` inference across 34 canonical classes with softmax probability output and top-`k` candidate ranking.
- **Unknown-plant handling:** threshold-based rejection (`UNKNOWN`) and registry-membership verification against `shared/constants/plant-classes.json`.
- **Multi-image evidence fusion:** independent per-image analysis followed by conservative weighted-vote consensus across up to 8 images per observation.
- **Visual explainability:** thread-safe, native-hook Grad-CAM heatmap generation returned as Base64-encoded JPEGs alongside locally saved debug artifacts.
- **API contract enforcement:** FastAPI endpoints with strict Pydantic (`extra="forbid"`) validation matching `shared/contracts/ai-response.schema.json`.

**Out of scope for the AI service:** database access (PostgreSQL), authentication, medicinal knowledge/RAG retrieval, and direct mobile/web client exposure.

---

## 3. Key Features

- **34-class Ayurvedic plant classification** using `EfficientNetV2-S` (`300 × 300` RGB input for the default `production` variant).
- **Single- and multi-image inference** supporting **1–8 images** per request with order preservation.
- **Portrait-safe image quality screening** rejecting blurry, dark, overexposed, low-resolution, or extreme-aspect-ratio images before inference.
- **Streaming upload & decompression-bomb protection** enforcing byte, pixel, and format limits before full decoding.
- **Conservative unknown detection** with `UNKNOWN` fallback when confidence falls below threshold or a predicted class is absent from the shared plant registry.
- **Base64 Grad-CAM heatmaps** generated via native PyTorch hooks with graceful degradation (classification succeeds even if heatmap generation fails).
- **Strict canonical JSON response** validated against `AIResponse` and `shared/contracts/ai-response.schema.json`.
- **Automated safety & regression test suite** covering API routes, upload limits, quality checks, fusion logic, Grad-CAM thread safety, and schema conformance.

---

## 4. Improvements After Review 1

Key changes verified in the `feature/person1-ai` commit history (notably `df6147e`, `d235fe5`, `d523c93`, and `e08a0a3`):

### Dataset & Evaluation Tooling
- Added `ai-service/app/data/dataset.py` enforcing the 34 canonical classes and separating split loading from training augmentation.
- Added exact-duplicate and perceptual-hash auditing scripts under `ai-service/scripts/` (e.g., `global_exact_duplicate_audit.py`, `full_cross_class_phash_audit.py`, `cross_source_phash_audit.py`, `audit_distance2_sha256.py`, and conflict-quarantine scripts).
- Added `ai-service/scripts/evaluate_test_set.py` and committed held-out test-set evaluation artifacts under `ai-service/artifacts/evaluation/` (`evaluation_summary.json`, `per_class_metrics.csv`, `confusion_matrix.csv`, `misclassified_images.csv`, `test_predictions.csv`, `evaluation_errors.json`).
- Added `ai-service/scripts/calibrate_unknown.py` as a validation-only calibration script (not yet run against saved validation score arrays in this branch).

### Image Processing & Upload Safety
- Added streaming request-body limit middleware (`app/api/upload_limits.py`) with `65 MiB` body cap and multipart disconnect cleanup (`UploadClientDisconnected`).
- Hardened `read_uploaded_image()` in `app/api/routes.py` with two-pass verification (`Image.verify()` + format consistency check), decompression-bomb protection (`Image.DecompressionBombWarning` → HTTP `413`), per-image (`12 MiB`, `20 MP`) and combined (`64 MiB`, `40 MP`) limits, EXIF orientation correction (tag `274`), and avoidable-copy RGB handling.
- Updated `ImageQualityChecker` (`e08a0a3`): lowered minimum dimensions from `384 × 250` to **`224 × 224`**, switched resolution checks to portrait-safe `min(width, height)`/`max(width, height)` comparisons, and avoided unnecessary EXIF transpose copies when tag `274` is absent.

### Classification, Unknown Detection & Multi-Image Fusion
- Added `MODEL_VARIANTS` configuration in `app/inference/predictor.py` (`production` at `300 × 300`, default; `candidate_v1` placeholder at `384 × 384`) and thread-safe inference locking (`RLock`).
- Updated `UnknownDetector` (`e08a0a3`): raised class default `confidence_threshold` from `0.70` to `0.95`, expanded valid `embedding_similarity` range to `[-1.0, 1.0]`, and configured the runtime API route (`app/api/routes.py`) with `confidence_threshold=0.60`.
- Added class-name alias handling (`"Aloe_Vera"` → `"Aloevera"`) in `app/models/plant_registry.py` so model labels resolve to `shared/constants/plant-classes.json`.
- Removed `evidence_types` from the public `POST /ai/analyze` multipart contract (`e08a0a3`); uploaded images are assigned internal `"OTHER"` evidence type while `EvidenceFusion` retains support for all 8 internal types.
- Refined multi-image fusion in `app/pipeline.py` so poor-quality images are excluded before voting, individual images below the single-image threshold can still participate in weighted consensus, and missing numeric class indices or missing registry entries force rejection.

### Grad-CAM & Response Contract
- Replaced external Grad-CAM library calls with native PyTorch forward/full-backward hooks (`app/explainability/gradcam.py`), sharing `predictor.inference_lock` with inference.
- Added `MAX_VISUALIZATION_SIDE = 1024` downscaling, guaranteed tensor/gradient cleanup, safe UUID-based filenames with exclusive file creation (`"xb"`) and partial-file rollback, and shutdown hook removal in FastAPI `lifespan`.
- Switched heatmap transport in `app/schemas/response.py`, `app/schemas/response_builder.py`, and both `ai-response.schema.json` files to **Base64-encoded JPEG** objects (`image_index`, `image_data`, `media_type`).
- Wrapped Grad-CAM generation in error handling so heatmap failures are logged without failing plant identification.

### API & Testing
- Added Pydantic `AIResponse.model_validate(...)` enforcement with `extra="forbid"`, `run_in_threadpool(...)` execution for blocking inference, generic HTTP `500` error masking, and explicit resource cleanup (`finally`) for PIL images and `UploadFile` handles.
- Added four pytest modules under `ai-service/tests/`: `test_api_routes.py`, `test_evidence_fusion.py`, `test_image_quality_pipeline.py`, and `test_pipeline_safety.py`.

---

## 5. Dataset Preparation and Organization

### Sources and Scope
Per the existing project documentation (`ai-service/README.md` and prior root `README.md`), the dataset combines curated images from **Kaggle**, **DIMPSAR**, and **iNaturalist** across **34 medicinal plant classes**.

### Directory Structure (`app/data/dataset.py`)
`DravyaSetuDataset` expects split directories organized by canonical class name:

```text
dataset_root/
├── train/
│   ├── Aloe_Vera/
│   ├── Amla/
│   └── ... (34 classes)
├── validation/
│   ├── Aloe_Vera/
│   └── ... (34 classes)
└── test/
    ├── Aloe_Vera/
    └── ... (34 classes)
```

Supported dataset extensions in `app/data/dataset.py`: `.jpg`, `.jpeg`, `.png`, `.bmp`, `.webp`. Validation and test splits are kept separate from training augmentation.

### Split Distribution

| Split | Images | Verification Status |
|-------|-------:|---------------------|
| Training | 4,793 | Documented in `ai-service/README.md` (raw files not in repo) |
| Validation | 612 | Documented in `ai-service/README.md` (raw files not in repo) |
| Held-out Test | **612** | **Verified** by `ai-service/artifacts/evaluation/evaluation_summary.json` and `per_class_metrics.csv` (18 images × 34 classes) |
| **Total** | **6,017** | Documented in `ai-service/README.md` (`~177`/class; `Lemon_grass` listed as `176`) |

> **Data Leakage Policy:** The held-out test set is strictly separate from model training and threshold tuning. `ai-service/scripts/calibrate_unknown.py` explicitly states that threshold calibration must use **validation** data only (`artifacts/embeddings/validation_unknown_scores.npz`).

### Duplicate Detection & Quality Audit Scripts
Raw datasets are stored outside Git (local paths such as `D:\DravyaSetu\datasets\final_split\test` and `D:\DravyaSetu\datasets\v2_expansion` appear in scripts). The following preparation and leakage-prevention scripts are committed in `ai-service/scripts/`:

- **Exact duplicate detection (SHA-256):** `exact_duplicate_audit.py`, `global_exact_duplicate_audit.py`, `audit_distance2_sha256.py`
- **Perceptual hash (`pHash`) near-duplicate & cross-class audits:** `full_cross_class_phash_audit.py` (64-bit pHash split into four 16-bit buckets, Hamming distance `<= 6`), `cross_source_phash_audit.py`, `review_full_phash_conflicts.py`
- **Quarantine & curation:** `quarantine_ganike_nagadali_distance0.py`, `quarantine_ganike_nagadali_distance2.py`, `quarantine_remaining_ganike_nagadali.py`, `dedup_inat.py`, `validate_inat_quality.py`, `audit_inat_originals.py`
- **Manifest & source tracking:** `build_global_candidate_manifest.py`, `build_unified_manifest.py`, `source_inventory.py`

### Supported Plants (34 Classes)

| Index | Model Class (`class_mapping.json`) | Plant ID | Common Name | Scientific Name |
|------:|--------------------------------------|----------|-------------|-----------------|
| 0 | `Aloe_Vera` *(alias → `Aloevera`)* | `PLANT_001` | Aloe Vera | *Aloe vera* (L.) Burm.f. |
| 1 | `Amla` | `PLANT_002` | Indian Gooseberry | *Phyllanthus emblica* L. |
| 2 | `Amruta_Balli` | `PLANT_003` | Heart-leaved Moonseed | *Tinospora cordifolia* (Willd.) Miers |
| 3 | `Arali` | `PLANT_004` | Sacred Fig / Peepal Tree | *Ficus religiosa* L. |
| 4 | `Ashoka` | `PLANT_005` | Ashoka Tree | *Saraca asoca* (Roxb.) Willd. |
| 5 | `Ashwagandha` | `PLANT_006` | Indian Ginseng / Winter Cherry | *Withania somnifera* (L.) Dunal |
| 6 | `Betel` | `PLANT_007` | Betel Leaf | *Piper betle* L. |
| 7 | `Betel_Nut` | `PLANT_008` | Areca Nut / Betel Nut Palm | *Areca catechu* L. |
| 8 | `Brahmi` | `PLANT_009` | Water Hyssop | *Bacopa monnieri* (L.) Wettst. |
| 9 | `Castor` | `PLANT_010` | Castor Bean Plant | *Ricinus communis* L. |
| 10 | `Curry_Leaf` | `PLANT_011` | Curry Leaf | *Murraya koenigii* (L.) Spreng. |
| 11 | `Doddapatre` | `PLANT_012` | Indian Borage / Mexican Mint | *Plectranthus amboinicus* (Lour.) Spreng. |
| 12 | `Ekka` | `PLANT_013` | Crown Flower / Giant Milkweed | *Calotropis gigantea* (L.) Dryand. / *Calotropis procera* |
| 13 | `Ganike` | `PLANT_014` | Black Nightshade / Makoi | *Solanum nigrum* L. |
| 14 | `Henna` | `PLANT_015` | Henna | *Lawsonia inermis* L. |
| 15 | `Hibiscus` | `PLANT_016` | Shoe Flower / China Rose | *Hibiscus rosa-sinensis* L. |
| 16 | `Honge` | `PLANT_017` | Indian Beech Tree | *Millettia pinnata* (L.) Panigrahi |
| 17 | `Insulin` | `PLANT_018` | Insulin Plant | *Chamaecostus cuspidatus* (Nees & Mart.) C.D.Specht & D.W.Stevens |
| 18 | `Jasmine` | `PLANT_019` | Jasmine | *Jasminum officinale* L. / *Jasminum sambac* |
| 19 | `Lemon` | `PLANT_020` | Lemon | *Citrus limon* (L.) Osbeck |
| 20 | `Lemon_grass` | `PLANT_021` | Lemongrass | *Cymbopogon citratus* (DC.) Stapf |
| 21 | `Mango` | `PLANT_022` | Mango Tree | *Mangifera indica* L. |
| 22 | `Mint` | `PLANT_023` | Mint / Spearmint | *Mentha spicata* L. / *Mentha piperita* |
| 23 | `Nagadali` | `PLANT_024` | Common Rue / Herb-of-Grace | *Ruta graveolens* L. |
| 24 | `Neem` | `PLANT_025` | Neem Tree / Indian Lilac | *Azadirachta indica* A.Juss. |
| 25 | `Nithyapushpa` | `PLANT_026` | Madagascar Periwinkle | *Catharanthus roseus* (L.) G.Don |
| 26 | `Nooni` | `PLANT_027` | Noni / Great Morinda / Indian Mulberry | *Morinda citrifolia* L. |
| 27 | `Pappaya` | `PLANT_028` | Papaya Tree | *Carica papaya* L. |
| 28 | `Pepper` | `PLANT_029` | Black Pepper | *Piper nigrum* L. |
| 29 | `Pomegranate` | `PLANT_030` | Pomegranate | *Punica granatum* L. |
| 30 | `Raktachandini` | `PLANT_031` | Red Sandalwood / Red Sanders | *Pterocarpus santalinus* L.f. |
| 31 | `Rose` | `PLANT_032` | Rose | *Rosa indica* L. / *Rosa damascena* |
| 32 | `Tulasi` | `PLANT_033` | Holy Basil | *Ocimum sanctum* L. |
| 33 | `Wood_sorel` | `PLANT_034` | Indian Sorrel / Creeping Wood Sorrel | *Oxalis corniculata* L. |

---

## 6. Model Architecture

Defined in `ai-service/app/models/classifier.py` and loaded via `ai-service/app/inference/predictor.py`:

| Property | Value (Verified) |
|----------|------------------|
| Backbone | `EfficientNetV2-S` (`torchvision.models.efficientnet_v2_s`) |
| Pretrained Weights | ImageNet (during training; `pretrained=False` when loading checkpoint) |
| Feature Embedding Size | `1280` (extracted by `get_features()` after `avgpool` + `flatten`) |
| Classification Head | `nn.Sequential(nn.Dropout(p=0.2), nn.Linear(1280, 34))` |
| Output Classes | `34` |
| Default Variant (`DRAVYASETU_MODEL_VARIANT`) | `production` (`300 × 300` RGB input) |
| Weights File | `ai-service/artifacts/models/efficientnet_v2_s.pth` (81,780,523 bytes) |
| Class Mapping File | `ai-service/artifacts/models/class_mapping.json` |
| Best Epoch (`model_metadata.json`) | `8` |
| Best Validation Accuracy (`model_metadata.json`) | `0.9804` (`0.9803921568627451`) |
| Held-Out Test Accuracy (`model_metadata.json`) | `0.9837` (`0.9836601307189542`) |
| Framework / Runtime Device | PyTorch `2.5.1` / `cpu` (default in `build_predictor()`) |

### Model Version & Dimension Discrepancies
- **`model_version` string:** `app/api/routes.py` explicitly passes `"efficientnetv2-s-dravyasetu-v2"`, whereas `DravyaSetuPipeline` and `ResponseBuilder` default to `"dravya-v2"` when called directly without overriding it.
- **`candidate_v1` variant:** `app/inference/predictor.py` defines a `candidate_v1` variant pointing to `artifacts/models/candidate_v1/dravya_efficientnetv2s_weights.pth` (`image_size=384`), but those candidate weights are **not** present in this branch.
- **Embedding input-size docstring:** `app/models/embeddings.py` docstrings and smoke test reference `[batch_size, 3, 384, 384]`, while the production classifier, `ImagePreprocessor`, and `model_metadata.json` use `300 × 300`.

---

## 7. Image Processing and Quality Screening

### 7.1 Upload Validation & Decoding (`app/api/routes.py`, `app/api/upload_limits.py`)

| Check | Limit / Rule | Error Status |
|-------|--------------|--------------|
| Request body size (streaming middleware) | `65 MiB` (`64 MiB + 1 MiB` overhead) | `413` |
| Image count | `1`–`8` images (`MAX_IMAGES = 8`) | `400` |
| Content-Type header | Must be present and start with `image/` | `400` |
| Empty file | `0` bytes rejected | `400` |
| Single image file size | `12 MiB` (`MAX_IMAGE_BYTES`) | `413` |
| Combined image file size | `64 MiB` (`MAX_TOTAL_IMAGE_BYTES`) | `413` |
| Decoded format allowlist | `BMP`, `GIF`, `JPEG`, `PNG`, `TIFF`, `WEBP` | `400` |
| Single image pixel count | `20,000,000` px (`20 MP`) | `413` |
| Combined image pixel count | `40,000,000` px (`40 MP`) | `413` |
| Decompression bomb warning | Promoted to error (`Image.DecompressionBombWarning`) | `413` |
| Two-pass integrity check | `Image.verify()` then re-open, format match check, and `load()` | `400` |
| Orientation & color | EXIF tag `274` transpose (`ImageOps.exif_transpose`), convert to `RGB` only if needed | — |

### 7.2 Quality Screening (`app/preprocessing/quality_checker.py`)

| Check | Default Threshold | Issue Code |
|-------|-------------------|------------|
| Resolution (portrait-safe) | `min(w, h) >= 224` and `max(w, h) >= 224` | `LOW_RESOLUTION` |
| Aspect ratio (`w / h`) | `0.25 <= aspect_ratio <= 4.0` | `INVALID_ASPECT_RATIO` |
| Mean grayscale brightness | `brightness >= 25.0` | `TOO_DARK` |
| Mean grayscale brightness | `brightness <= 235.0` | `OVEREXPOSED` |
| Sharpness (Laplacian variance, longest side scaled to `512 px`) | `blur_score >= 35.0` | `BLURRY` |
| Missing file / unreadable image | — | `IMAGE_NOT_FOUND` / `INVALID_IMAGE` |

A composite diagnostic `score` (`0.45 * sharpness + 0.30 * brightness + 0.25 * resolution`) is also computed, with `min_quality_score = 0.45`, **but the composite score alone does not reject an image**. Only explicit issue checks trigger rejection. When an image fails quality screening, the pipeline skips inference and Grad-CAM, sets `status="UNKNOWN"`, `plant_id=None`, `confidence=0.0`, and populates `warnings`.

### 7.3 Model Preprocessing (`app/preprocessing/image_preprocessor.py`)
1. Ensure PIL image is in `RGB` mode.
2. `transforms.Resize((300, 300))` (uses `image_size` from the active `MODEL_VARIANTS` entry).
3. `transforms.ToTensor()`.
4. `transforms.Normalize(mean, std)` using values from `EfficientNet_V2_S_Weights.DEFAULT.transforms()`.
5. Unsqueeze to batch shape `[1, 3, 300, 300]`.

---

## 8. Prediction and Confidence Handling

- `PlantPredictor.predict()` (`app/inference/predictor.py`) runs under `@torch.no_grad()` and acquires `self.inference_lock` (`RLock`) so inference never collides with Grad-CAM hooks.
- `ConfidenceCalculator` (`app/inference/confidence.py`) computes `softmax(logits / temperature)` and returns the top-`k` predictions (`top_k=5` in `PipelineConfig`).
- **Calibration status:** `build_predictor()` initializes `ConfidenceCalculator(temperature=1.0)`. No post-hoc temperature scaling has been fitted yet; reported values are raw softmax probabilities.
- **Alternatives:** Ranked highest-to-lowest in `ResponseBuilder._build_alternatives()`, excluding the primary `plant_id`. When `identification.status` is `"UNKNOWN"`, both `alternatives` and `similar_species` are returned as `[]`.
- **Similar species:** `EmbeddingExtractor` (`app/models/embeddings.py`) and `FaissSearch` (`app/similarity/faiss_search.py`, L2-normalized `IndexFlatIP` cosine search) are implemented as standalone modules, **but are not currently invoked by `DravyaSetuPipeline` during `/ai/analyze`**. As a result, `similar_species` is currently returned as `[]` in live API responses.

---

## 9. Unknown Plant Detection

Implemented in `ai-service/app/inference/unknown_detector.py`:

- Compares `classifier_confidence` against `confidence_threshold` and (when provided) `embedding_similarity` (range `[-1.0, 1.0]`) against `embedding_threshold` (`0.50`).
- **Runtime behavior:** `pipeline.py` currently passes `embedding_similarity=None`, so **only the classifier confidence threshold is active** in `/ai/analyze`.
- **Registry safety check:** Even if a prediction clears the threshold, `_apply_registry_metadata()` checks `shared/constants/plant-classes.json`. If the class is missing, `status` is downgraded to `"UNKNOWN"` and `plant_id` is set to `None`.
- **Single-image `UNKNOWN` confidence behavior:**
  - Quality-rejected image → `status="UNKNOWN"`, `plant_id=None`, `confidence=0.0`.
  - Quality-acceptable low-confidence image → `status="UNKNOWN"`, `plant_id=None`, `confidence=<top softmax score>`.

### Threshold Discrepancy Between Modules
- **FastAPI service (`app/api/routes.py`):** instantiates `UnknownDetector(confidence_threshold=0.60)`.
- **Module default (`app/inference/unknown_detector.py`):** `UnknownDetector.__init__` and `build_unknown_detector()` default to `confidence_threshold=0.95` (also tested by `test_pipeline_safety.py`).

---

## 10. Multi-Image Analysis and Evidence Fusion

Implemented in `ai-service/app/multi_image/evidence_fusion.py` and orchestrated by `DravyaSetuPipeline.analyze_images()`:

- Accepts up to **8 images** per request; all images share `observation_id = request_id`. Mixing `observation_id` values raises `ValueError`.
- **Evidence types:** The public `POST /ai/analyze` endpoint no longer accepts an `evidence_types` form field (`e08a0a3`); every uploaded image is assigned `"OTHER"` internally. `EvidenceFusion.DEFAULT_WEIGHTS` still retains weights for all 8 internal types:

| Evidence Type | Weight |
|---------------|--------|
| `WHOLE_PLANT` | `1.00` |
| `LEAF` | `1.00` |
| `FLOWER` | `0.95` |
| `FRUIT` | `0.95` |
| `STEM_BARK` | `0.85` |
| `ROOT` | `0.80` |
| `SEED` | `0.75` |
| `OTHER` *(assigned by API)* | `0.70` |

- **Fusion algorithm:**
  1. Each image is quality-checked and (if acceptable) classified independently; Grad-CAM is generated per acceptable image.
  2. Poor-quality images are excluded from voting (their quality warnings are still preserved in `warnings`).
  3. For each usable image with a numeric `class_index`, `class_scores[c] += confidence * weight` and `class_weights[c] += weight`.
  4. Winning class: `predicted_class = max(class_scores, key=class_scores.get)`.
  5. Agreement ratio: `class_weights[predicted_class] / total_weight`. Accepted only if `agreement_ratio >= 0.80` (`MIN_AGREEMENT_RATIO = 0.80`).
  6. Conservative confidence: `min(supporting_confidences[predicted_class])` (the lowest confidence among images voting for the winner, not a combined calibrated probability).
  7. `fusion_result.accepted` is forced to `False` if any usable image lacked a numeric class index or if the winning class is missing from the official plant registry.
  8. **Note on `ResponseBuilder`:** In `build_multi_image_response()`, when `fusion_accepted` is `True`, `status` is copied from the first matching usable image (`self._normalise_status(matching_result.status)`). Therefore, if every image supporting the consensus individually scored below `0.60`, the final response status remains `"UNKNOWN"`.
  9. If a multi-image response ends with `status != "KNOWN"`, `plant_id` is `None`, `confidence` is `0.0`, and `alternatives`/`similar_species` are `[]`.

- **Image-to-result association:** Image order is preserved end-to-end; each heatmap entry carries a 1-based `image_index` matching its position in the uploaded `images` list.

---

## 11. Grad-CAM Explainability

Implemented in `ai-service/app/explainability/gradcam.py` and integrated via `DravyaSetuPipeline._add_gradcam()`:

- **Method:** Native PyTorch forward and full backward hooks attached to `self.model.model.features[-1]`. *(Note: `grad-cam==1.5.5` remains listed in `requirements.txt` and `Dockerfile`, but runtime code does not import it.)*
- **Concurrency safety:** Shares `predictor.inference_lock` with `PlantPredictor.predict()`, preventing interleaved hook state across threads.
- **Visualization sizing:** Original image is resized so its longest side is at most `MAX_VISUALIZATION_SIDE = 1024 px` (aspect-ratio preserving Lanczos). The ReLU-activated CAM is bilinearly interpolated to that size and blended with the original (`alpha=0.45`).
- **Resource cleanup:** Activations, gradients, and intermediate tensors are cleared in `finally` (`zero_grad(set_to_none=True)`). Registered hooks are removed during FastAPI `lifespan` shutdown.
- **Local artifact persistence:** `_original.jpg`, `_heatmap.jpg`, and `_overlay.jpg` (JPEG quality `90`) are written under `ai-service/artifacts/gradcam/` (mounted at `/artifacts/gradcam`) using sanitized prefixes, UUID hex suffixes, exclusive creation (`"xb"`), and rollback on write failure.
- **API transport:** Only the heatmap JPEG is serialized into the JSON response as Base64-encoded ASCII bytes:
  - `image_index`: 1-based integer matching upload order (`>= 1`)
  - `image_data`: Base64-encoded JPEG string (`min_length=1`)
  - `media_type`: `"image/jpeg"`
- **Graceful failure:** Any exception during Grad-CAM generation or encoding is logged and caught; the failed heatmap is omitted from `explanation.heatmaps` while the plant identification result is still returned.

---

## 12. AI API Documentation

### Endpoints (`app/main.py`, `app/api/routes.py`)

| Method | Path | Purpose |
|--------|------|---------|
| `GET` | `/` | Service banner (`{"service": "DravyaSetu AI Service", "status": "running"}`) |
| `GET` | `/health` | Health check (`{"status": "healthy"}`) |
| `POST` | `/ai/analyze` | Single- or multi-image plant identification |
| `GET` | `/artifacts/gradcam/{filename}` | Static serving of saved debug Grad-CAM JPEGs |

### `POST /ai/analyze` Request (`multipart/form-data`)

| Field | Type | Required | Description |
|-------|------|----------|-------------|
| `images` | `File[]` | Yes | 1–8 image files (`BMP`, `GIF`, `JPEG`, `PNG`, `TIFF`, `WEBP`); max `12 MiB` / `20 MP` each, `64 MiB` / `40 MP` combined |
| `request_id` | `string` | No | Client tracking ID; UUIDv4 generated if omitted |

> **Backend Integration Note:** `docs/api/ai-api.md` still describes an older `multipart/mixed` response (`file_name`, `content_id`) and `shared/sample-data/sample-ai-response.json` still shows `heatmap_url`. The active implementation (`routes.py`, `response.py`, `response_builder.py`) and both `ai-response.schema.json` contracts return **`application/json` with Base64 `image_data`**.

### Request Examples

**cURL:**
```bash
curl -X POST "http://127.0.0.1:8000/ai/analyze" \
  -F "images=@leaf1.jpg" \
  -F "images=@leaf2.jpg" \
  -F "request_id=req-001"
```

**Python:**
```python
import requests

files = [
    ("images", open("leaf1.jpg", "rb")),
    ("images", open("leaf2.jpg", "rb")),
]
response = requests.post(
    "http://127.0.0.1:8000/ai/analyze",
    files=files,
    data={"request_id": "req-001"},
)
print(response.json())
```

### Error Responses

| Status | Trigger |
|--------|---------|
| `400` | Missing/empty upload, `> 8` images, missing or non-`image/*` content type, unsupported format, corrupt/truncated image |
| `413` | Request body `> 65 MiB`, single file `> 12 MiB`, combined `> 64 MiB`, single image `> 20 MP`, combined `> 40 MP`, decompression bomb |
| `500` | Unhandled inference/pipeline exception (returns generic `"AI pipeline execution failed."`; details are logged server-side) |

---

## 13. Response Schema

Enforced by Pydantic (`AIResponse` in `ai-service/app/schemas/response.py`, `ConfigDict(extra="forbid")`) and aligned with `shared/contracts/ai-response.schema.json` and `ai-service/shared/contracts/ai-response.schema.json`.

### Top-Level Fields

| Field | Type | Constraints / Description |
|-------|------|---------------------------|
| `request_id` | `string` | Echoed or auto-generated UUIDv4 |
| `model_version` | `string` | `"efficientnetv2-s-dravyasetu-v2"` from `/ai/analyze` (`"dravya-v2"` pipeline default) |
| `image_quality` | `object` | `{ acceptable: bool, issues: string[] }` |
| `identification` | `object` | `{ status: "KNOWN" \| "UNKNOWN", plant_id: string \| null, confidence: float [0.0..1.0] }` |
| `alternatives` | `object[]` | `[{ plant_id, common_name, scientific_name, confidence [0.0..1.0] }]` (empty if `UNKNOWN`) |
| `similar_species` | `object[]` | `[{ plant_id, name, similarity [0.0..1.0] }]` (currently `[]`) |
| `explanation` | `object` | `{ method: "GRAD_CAM", heatmaps: [{ image_index >= 1, image_data (base64 JPEG), media_type: "image/jpeg" }] }` |
| `multi_image` | `object` | `{ used: bool, image_count: int >= 1 }` |
| `warnings` | `string[]` | Deduplicated human-readable quality messages |

### Example: Known Plant (Multi-Image)

```json
{
  "request_id": "req-001",
  "model_version": "efficientnetv2-s-dravyasetu-v2",
  "image_quality": {
    "acceptable": true,
    "issues": []
  },
  "identification": {
    "status": "KNOWN",
    "plant_id": "PLANT_003",
    "confidence": 0.9993
  },
  "alternatives": [
    {
      "plant_id": "PLANT_034",
      "common_name": "Indian Sorrel / Creeping Wood Sorrel",
      "scientific_name": "Oxalis corniculata L.",
      "confidence": 0.00009
    }
  ],
  "similar_species": [],
  "explanation": {
    "method": "GRAD_CAM",
    "heatmaps": [
      {
        "image_index": 1,
        "image_data": "<base64-encoded JPEG heatmap>",
        "media_type": "image/jpeg"
      },
      {
        "image_index": 2,
        "image_data": "<base64-encoded JPEG heatmap>",
        "media_type": "image/jpeg"
      }
    ]
  },
  "multi_image": {
    "used": true,
    "image_count": 2
  },
  "warnings": []
}
```

### Example: Unknown Plant (Quality-Acceptable, Below Threshold)

```json
{
  "request_id": "req-002",
  "model_version": "efficientnetv2-s-dravyasetu-v2",
  "image_quality": {
    "acceptable": true,
    "issues": []
  },
  "identification": {
    "status": "UNKNOWN",
    "plant_id": null,
    "confidence": 0.5745
  },
  "alternatives": [],
  "similar_species": [],
  "explanation": {
    "method": "GRAD_CAM",
    "heatmaps": [
      {
        "image_index": 1,
        "image_data": "<base64-encoded JPEG heatmap>",
        "media_type": "image/jpeg"
      }
    ]
  },
  "multi_image": {
    "used": false,
    "image_count": 1
  },
  "warnings": []
}
```

### Example: Poor Image Quality (Rejected Before Inference)

```json
{
  "request_id": "req-003",
  "model_version": "efficientnetv2-s-dravyasetu-v2",
  "image_quality": {
    "acceptable": false,
    "issues": ["TOO_DARK", "BLURRY"]
  },
  "identification": {
    "status": "UNKNOWN",
    "plant_id": null,
    "confidence": 0.0
  },
  "alternatives": [],
  "similar_species": [],
  "explanation": {
    "method": "GRAD_CAM",
    "heatmaps": []
  },
  "multi_image": {
    "used": false,
    "image_count": 1
  },
  "warnings": [
    "The image is too dark. Capture it in better lighting.",
    "The image appears blurry. Hold the camera steady and retry.",
    "Image 'photo.jpg' did not pass the image-quality checks."
  ]
}
```

---

## 14. Architecture and Workflow Diagrams

### Repository Structure (`ai-service/`)

```text
ai-service/
├── app/
│   ├── main.py                       # FastAPI app, lifespan cleanup, middleware, /health
│   ├── pipeline.py                   # Single- and multi-image orchestration
│   ├── api/
│   │   ├── routes.py                 # POST /ai/analyze, upload validation & decoding
│   │   └── upload_limits.py          # Streaming 65 MiB body-limit middleware
│   ├── data/
│   │   └── dataset.py                # 34-class PyTorch dataset loader
│   ├── models/
│   │   ├── classifier.py             # EfficientNetV2-S architecture
│   │   ├── embeddings.py             # 1280-D L2-normalized embedding extractor (not wired into API)
│   │   └── plant_registry.py         # shared/constants/plant-classes.json lookup + alias
│   ├── preprocessing/
│   │   ├── image_preprocessor.py     # Resize (300×300), ToTensor, ImageNet Normalize
│   │   └── quality_checker.py        # Resolution, aspect ratio, brightness, blur checks
│   ├── inference/
│   │   ├── predictor.py              # Variant loader, RLock-protected inference
│   │   ├── confidence.py             # Softmax & top-k ranking
│   │   └── unknown_detector.py       # Confidence threshold gate (0.60 in API, 0.95 default)
│   ├── multi_image/
│   │   └── evidence_fusion.py        # Weighted vote consensus (min_agreement_ratio=0.80)
│   ├── explainability/
│   │   └── gradcam.py                # Native-hook Grad-CAM, JPEG saving & cleanup
│   ├── similarity/
│   │   └── faiss_search.py           # FAISS IndexFlatIP search (not wired into API)
│   └── schemas/
│       ├── response.py               # Strict Pydantic AIResponse models
│       └── response_builder.py       # Internal result → canonical API response
├── artifacts/
│   ├── models/                       # efficientnet_v2_s.pth, class_mapping.json, model_metadata.json
│   └── evaluation/                   # Held-out test evaluation outputs (612 images)
├── scripts/                          # Dataset curation, dedup/pHash audits, evaluation
├── tests/                            # 4 pytest suites
├── Dockerfile
├── docker-compose.yml
└── requirements.txt
```

### Actual Inference Pipeline Workflow

This diagram reflects the exact execution order in `app/api/upload_limits.py`, `app/api/routes.py`, `app/pipeline.py`, and `app/schemas/response_builder.py`:

```mermaid
flowchart TD
    A["HTTP POST /ai/analyze<br/>(1-8 images, optional request_id)"] --> B{"Body size <= 65 MiB?<br/>(AnalyzeRequestBodyLimitMiddleware)"}
    B -- No --> E413["HTTP 413 Request Too Large"]
    B -- Yes --> C["Validate upload count, content-type,<br/>bytes (12 MiB / 64 MiB), pixels (20 MP / 40 MP),<br/>format & decompression-bomb check"]
    C -- Fail --> E400["HTTP 400 / 413"]
    C -- Pass --> D["Decode image: verify, load,<br/>EXIF transpose (tag 274), RGB conversion"]
    D --> Q{"Per-image Quality Screening<br/>(224x224, aspect 0.25-4.0,<br/>brightness 25-235, blur >= 35)"}
    Q -- Reject --> QR["InternalImageResult:<br/>acceptable=false, status=UNKNOWN,<br/>confidence=0.0, warnings added"]
    Q -- Pass --> P["ImagePreprocessor:<br/>Resize 300x300, ToTensor,<br/>ImageNet Normalize"]
    P --> M["EfficientNetV2-S Forward Pass<br/>(RLock-protected, no_grad)"]
    M --> S["Softmax Confidence & Top-5 Alternatives<br/>(ConfidenceCalculator, T=1.0)"]
    S --> U["UnknownDetector:<br/>confidence >= 0.60?<br/>(embedding_similarity=None)"]
    U --> REG["Registry Lookup<br/>(single-image path applies here;<br/>multi-image applies after fusion)"]
    REG --> G["Grad-CAM Generation<br/>(native hooks, max side 1024px,<br/>JPEG save + Base64 encode)"]
    G -- Error --> GL["Log error, omit heatmap,<br/>keep prediction"]
    G -- OK --> HM["Attach Base64 JPEG<br/>(1-based image_index)"]
    QR --> MODE{"Multiple images?"}
    GL --> MODE
    HM --> MODE
    MODE -- "No (1 image)" --> RB["ResponseBuilder:<br/>build_single_image_response"]
    MODE -- "Yes (2-8 images)" --> EF["EvidenceFusion (usable images only):<br/>weighted vote (OTHER=0.70),<br/>agreement >= 0.80, min supporting conf"]
    EF --> MREG["Apply plant registry metadata<br/>(reject fusion if winner unregistered)"]
    MREG --> MRB["ResponseBuilder:<br/>build_multi_image_response"]
    RB --> VAL["AIResponse.model_validate<br/>(extra='forbid')"]
    MRB --> VAL
    VAL --> RES["JSON Response (HTTP 200)"]
```

*(Note: `build_single_image_response` and `build_multi_image_response` return `alternatives` populated when `status == "KNOWN"`; `similar_species` is currently `[]` because embedding extraction/FAISS search are not wired into `pipeline.py`.)*

---

## 15. Installation and Local Execution

### Prerequisites
- Python `3.11+`
- Trained checkpoint at `ai-service/artifacts/models/efficientnet_v2_s.pth` (included in this branch)
- Shared plant registry at `shared/constants/plant-classes.json` (included in this branch)

### Local Setup (Python)

```bash
cd ai-service
python -m venv .venv311
# Windows:
.venv311\Scripts\activate
# Linux/macOS:
# source .venv311/bin/activate

pip install -r requirements.txt
uvicorn app.main:app --host 127.0.0.1 --port 8000
```

Interactive OpenAPI docs: http://127.0.0.1:8000/docs

### Docker Execution

```bash
# Build from repository root
docker build -f ai-service/Dockerfile -t dravyasetu-ai .
docker run -p 8000:8000 dravyasetu-ai
```

Or with Compose from `ai-service/`:

```bash
cd ai-service
docker compose up --build
```

---

## 16. Testing and Evaluation

### Test Suite Coverage (`ai-service/tests/`)

| File | What It Verifies |
|------|------------------|
| `test_api_routes.py` | OpenAPI omits `evidence_types`, `request_id` preservation/generation, concurrent single/multi requests, upload ordering, max 8 images, byte/pixel limits, decompression/dimension guards, EXIF rotation, RGB copy avoidance, corrupt images, resource cleanup, HTTP `500` error masking |
| `test_evidence_fusion.py` | Unanimous acceptance, strong disagreement rejection, all 8 evidence types, 5-`SEED`/1-`WHOLE_PLANT` regression, supporting image lists, empty/cross-observation rejection |
| `test_image_quality_pipeline.py` | Blur, dark, overexposed, and low-resolution rejection before prediction, valid image acceptance, EXIF orientation, RGB reuse |
| `test_pipeline_safety.py` | High-res preprocessing & Grad-CAM, extreme aspect ratio, multi-image alignment & positional Grad-CAM order, low-confidence & unregistered-class handling, `RLock` thread safety, hook cleanup, JSON Schema conformance (`ai-response.schema.json`), safe unique filenames, streaming body limit, multipart disconnect, shutdown hook cleanup |

### Running Tests

```bash
cd ai-service

# API route tests
python -m pytest tests/test_api_routes.py -v

# Evidence fusion tests
python -m pytest tests/test_evidence_fusion.py -v

# Full pytest suite
python -m pytest tests -v
```

> **Test Count Status:** `pytest` was not installed in the documentation verification environment, so no live pass count is reported here. Note that unit/integration tests verify **software behavior and contract safety** (using mocked predictors in route/pipeline tests) — they do **not** measure real-world plant classification accuracy.

### Held-Out Test Set Evaluation (`ai-service/artifacts/evaluation/`)

Evaluation script: `ai-service/scripts/evaluate_test_set.py` (reads local held-out test folder configured at `D:\DravyaSetu\datasets\final_split\test`).

```bash
cd ai-service
python -m scripts.evaluate_test_set
```

Verified metrics from `ai-service/artifacts/evaluation/evaluation_summary.json` (612 held-out images, 18 per class, 0 processing errors):

| Metric | Value |
|--------|------:|
| Images Found / Processed | `612 / 612` |
| Processing Errors | `0` |
| Correct / Incorrect | `602 / 10` |
| Accuracy | `98.37%` (`0.983660`) |
| Macro Precision | `98.40%` (`0.983972`) |
| Macro Recall | `98.37%` (`0.983660`) |
| Macro F1-Score | `98.34%` (`0.983354`) |
| Weighted F1-Score | `98.34%` (`0.983354`) |

Lowest per-class F1 scores (`per_class_metrics.csv`):
- `Curry_Leaf`: Precision `0.9375`, Recall `0.8333`, F1 `0.8824` (3 misclassifications)
- `Wood_sorel`: Precision `1.0000`, Recall `0.8333`, F1 `0.9091` (3 misclassifications)
- `Ganike`, `Pappaya`, `Tulasi`: F1 `0.9444` each (1 misclassification each)

Misclassified held-out examples (`misclassified_images.csv`) include high-confidence errors such as `Pappaya` → `Castor` (`0.9969`), `Wood_sorel` → `Ganike` (`0.9227`), and `Curry_Leaf` → `Pepper` (`0.8566`).

---

## 17. Current Limitations and Future Improvements

### Known Limitations
- **Real-world prediction errors:** Reported errors occur on real-world user photographs outside the curated benchmark split. The model should **not** be treated as fully production-validated.
- **Uncalibrated confidence scores:** `ConfidenceCalculator` uses `temperature=1.0` (raw softmax), so probabilities can be overconfident on ambiguous or out-of-distribution inputs (as seen in the `0.9969` misclassification in `misclassified_images.csv`).
- **Confidence-only unknown detection:** `EmbeddingExtractor` and `FaissSearch` are not wired into `DravyaSetuPipeline`; `embedding_similarity` is always `None` at runtime, so `similar_species` is always `[]`.
- **Module discrepancies:**
  - Unknown threshold: `0.60` in `app/api/routes.py` vs. `0.95` default in `app/inference/unknown_detector.py`.
  - Model version: `"efficientnetv2-s-dravyasetu-v2"` in `routes.py` vs. `"dravya-v2"` default in `pipeline.py` and `response_builder.py`.
  - API documentation drift: `docs/api/ai-api.md` still describes `multipart/mixed` heatmaps and `shared/sample-data/sample-ai-response.json` still shows `heatmap_url`.
  - `modal_app.py` is referenced by the live URL but is not tracked in `feature/person1-ai`.
- **Raw dataset not in Git:** Training/validation counts (`4,793` / `612`) are referenced from `ai-service/README.md` and cannot be re-counted from repository contents alone.

### Planned Future Improvements
- Collect and annotate an expanded real-world field dataset (diverse lighting, backgrounds, growth stages, and non-leaf plant parts) and run a dedicated out-of-distribution benchmark.
- Wire `EmbeddingExtractor` and `FaissSearch` into `DravyaSetuPipeline` to populate `similar_species` and enable hybrid unknown detection.
- Fit temperature scaling and unknown-detection thresholds strictly on **validation** data using `scripts/calibrate_unknown.py`.
- Reconcile stale docs (`docs/api/ai-api.md`, `shared/sample-data/sample-ai-response.json`) and align default constants (`confidence_threshold`, `model_version`) across modules.
- Track `candidate_v1` evaluation results cleanly before promoting any new checkpoint over `production`.

---

## License

This project is part of the DravyaSetu initiative for Ayurvedic medicinal plant identification research.
