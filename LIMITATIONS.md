# Important Limitations

## Embedding Models Not Supported

⚠️ **CRITICAL LIMITATION**: While this custom image successfully upgrades the transformers library to support ModernBERT architecture, **the KServe HuggingFace server does NOT support embedding/feature-extraction tasks**.

### What Works

This custom image enables you to deploy ModernBERT-based models for these tasks:
- ✅ Text classification (`sequence_classification`)
- ✅ Token classification (`token_classification`)
- ✅ Masked language modeling (`fill_mask`)
- ✅ Text generation (`text_generation`)
- ✅ Seq2Seq tasks (`text2text_generation`)

### What Doesn't Work

- ❌ **Embedding generation** (`feature-extraction`)
- ❌ Semantic similarity
- ❌ Vector/embedding retrieval

### Error Messages You'll See

When trying to use ModernBERT embedding models (like IBM Granite Embedding English R2):

```
Failed to start model server: Unsupported task: feature-extraction.
Currently supported tasks are: fill_mask, sequence_classification, text_generation,
token_classification, text2text_generation
```

Or:

```
Failed to start model server: Task couldn't be inferred from ModernBertModel.
Please manually set `task` option.
```

## Why This Limitation Exists

The KServe HuggingFace server is built on top of the `transformers` library's `pipeline` API, which has a predefined set of supported tasks. Embedding generation (`feature-extraction`) is **not one of them** in the KServe implementation, even though the transformers library itself supports it.

This is an architectural limitation of the KServe HuggingFace server, not the transformers library or ModernBERT.

## Recommended Alternative for Embedding Models

For deploying embedding models like IBM Granite Embedding English R2, use **HuggingFace Text Embeddings Inference (TEI)** instead:

### Option 1: HuggingFace TEI (Recommended)

**Pros:**
- ✅ Native support for embedding models
- ✅ Optimized for embedding workloads
- ✅ GPU-accelerated inference
- ✅ Production-ready with health checks
- ✅ Support for ModernBERT out of the box

**Example Deployment:**

```yaml
apiVersion: apps/v1
kind: Deployment
metadata:
  name: granite-embedding
  namespace: akram-models
spec:
  replicas: 1
  selector:
    matchLabels:
      app: granite-embedding
  template:
    metadata:
      labels:
        app: granite-embedding
    spec:
      containers:
      - name: tei
        image: ghcr.io/huggingface/text-embeddings-inference:latest
        args:
          - --model-id
          - /mnt/models
          - --port
          - "8080"
        ports:
        - containerPort: 8080
        resources:
          limits:
            nvidia.com/gpu: "1"
        volumeMounts:
        - name: model-storage
          mountPath: /mnt/models
      tolerations:
      - key: nvidia.com/gpu
        operator: Exists
        effect: NoSchedule
      volumes:
      - name: model-storage
        persistentVolumeClaim:
          claimName: granite-embedding-storage
---
apiVersion: v1
kind: Service
metadata:
  name: granite-embedding
  namespace: akram-models
spec:
  selector:
    app: granite-embedding
  ports:
  - port: 8080
    targetPort: 8080
```

**API Usage:**

```bash
curl -X POST http://granite-embedding.akram-models.svc.cluster.local:8080/embed \
  -H "Content-Type: application/json" \
  -d '{"inputs": "Your text here"}'
```

### Option 2: vLLM (for compatible models)

vLLM supports some embedding models, but has limited ModernBERT support. Check compatibility first.

### Option 3: Custom Inference Server

Build a custom inference server using the transformers library directly:

```python
from transformers import AutoModel, AutoTokenizer
import torch

model = AutoModel.from_pretrained("ibm-granite/granite-embedding-english-r2")
tokenizer = AutoTokenizer.from_pretrained("ibm-granite/granite-embedding-english-r2")

def generate_embeddings(text):
    inputs = tokenizer(text, return_tensors="pt")
    with torch.no_grad():
        outputs = model(**inputs)
    return outputs.last_hidden_state.mean(dim=1)
```

## When to Use This Custom Image

This custom image is useful when you want to deploy **ModernBERT-based models for classification or generation tasks**, not embeddings.

### Example Use Case: ModernBERT for Text Classification

If a ModernBERT model is fine-tuned for sentiment analysis or other classification tasks:

```yaml
apiVersion: serving.kserve.io/v1alpha1
kind: ServingRuntime
metadata:
  name: huggingface-modernbert-runtime
spec:
  containers:
    - name: kserve-container
      image: image-registry.openshift-image-registry.svc:5000/your-namespace/kserve-huggingfaceserver-modernbert:latest
      args:
        - --model_name=modernbert-classifier
        - --model_dir=/mnt/models
        - --task=sequence_classification  # Supported!
```

## Summary

| Use Case | Solution | KServe HF Server | TEI | Custom Server |
|----------|----------|------------------|-----|---------------|
| **Embeddings** | ModernBERT models | ❌ Not supported | ✅ Recommended | ✅ Alternative |
| **Classification** | ModernBERT models | ✅ Supported (with this image) | ❌ | ✅ |
| **Generation** | ModernBERT models | ✅ Supported (with this image) | ❌ | ✅ |
| **BERT Embeddings** | Classic BERT | ❌ Not supported | ✅ | ✅ |
| **BERT Classification** | Classic BERT | ✅ (stock image) | ❌ | ✅ |

## Feedback

If you need embedding support in KServe, consider:
1. Using HuggingFace TEI (production-ready now)
2. Filing a feature request with the KServe project
3. Contributing a PR to add feature-extraction task support

## References

- [KServe HuggingFace Server Supported Tasks](https://github.com/kserve/kserve/blob/master/python/huggingfaceserver/huggingfaceserver/task.py)
- [HuggingFace Text Embeddings Inference](https://github.com/huggingface/text-embeddings-inference)
- [Transformers Pipeline Tasks](https://huggingface.co/docs/transformers/main_classes/pipelines)
