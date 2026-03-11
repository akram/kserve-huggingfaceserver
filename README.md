# KServe HuggingFace Server - ModernBERT Edition


## ⚠️ IMPORTANT LIMITATION

**This custom image does NOT support embedding models** (feature-extraction task). While it successfully upgrades transformers to support ModernBERT architecture, the KServe HuggingFace server only supports:
- Text classification
- Token classification
- Text generation
- Masked language modeling
- Seq2Seq tasks

**For embedding models like IBM Granite Embedding English R2**, use [HuggingFace Text Embeddings Inference (TEI)](https://github.com/huggingface/text-embeddings-inference) instead.

📖 **See [LIMITATIONS.md](./LIMITATIONS.md) for detailed explanation and alternatives.**

---

Custom KServe HuggingFace server with updated transformers library to support modern architectures like ModernBERT (IBM Granite embedding models).

## Why This Custom Image?

### The Problem

The official `kserve/huggingfaceserver:v0.13.0` uses an older version of the `transformers` library that doesn't recognize the **ModernBERT** architecture used by newer embedding models like:

- **IBM Granite Embedding English R2** (`ibm-granite/granite-embedding-english-r2`)
- Other ModernBERT-based models

When attempting to deploy these models, you get the error:

```
ValueError: The checkpoint you are trying to load has model type `modernbert`
but Transformers does not recognize this architecture. This could be because
of an issue with the checkpoint, or because your version of Transformers is out of date.
```

### The Solution

This custom image:
- **Extends** the official KServe HuggingFace server (`kserve/huggingfaceserver:v0.13.0`)
- **Upgrades** transformers library from ~4.30.x to 4.47.0+ (ModernBERT support added in 4.47.0)
- **Updates** related dependencies (torch, accelerate, tokenizers)
- **Maintains** full KServe compatibility and API compatibility

## What's Inside

### Updated Dependencies

| Package | Base Version | Updated Version | Reason |
|---------|-------------|-----------------|--------|
| transformers | ~4.30.x | >=4.47.0 | ModernBERT architecture support |
| torch | ~2.0.x | >=2.5.0 | Compatibility with newer transformers |
| accelerate | ~0.20.x | >=1.2.0 | Improved model loading |
| tokenizers | ~0.13.x | >=0.20.0 | Updated tokenizer implementations |

### Architecture Support

With this updated image, you can deploy:
- ✅ ModernBERT-based models (Granite, etc.)
- ✅ BERT, RoBERTa, DistilBERT (backward compatible)
- ✅ T5, BART, GPT models
- ✅ Any model supported by transformers 4.47.0+

## How to Build

### Option 1: Build in OpenShift (Recommended)

This is the preferred method for production deployments as it builds within your cluster.

#### Step 1: Push to GitHub

```bash
# Clone or create this repository
git clone https://github.com/akram/kserve-huggingfaceserver.git
cd kserve-huggingfaceserver

# Make changes if needed
# ...

# Commit and push
git add .
git commit -m "Custom KServe HuggingFace server with ModernBERT support"
git push origin main
```

#### Step 2: Create BuildConfig in OpenShift

```bash
# Apply the BuildConfig
oc apply -f openshift-buildconfig.yaml -n <your-namespace>

# Start the build
oc start-build kserve-huggingfaceserver-modernbert -n <your-namespace>

# Watch the build logs
oc logs -f bc/kserve-huggingfaceserver-modernbert -n <your-namespace>
```

The build typically takes **5-10 minutes** due to downloading PyTorch and CUDA dependencies.

#### Step 3: Verify the Build

```bash
# Check build status
oc get builds -n <your-namespace>

# Check the image stream
oc get imagestream kserve-huggingfaceserver-modernbert -n <your-namespace>

# Get the internal image reference
oc get is kserve-huggingfaceserver-modernbert -o jsonpath='{.status.dockerImageRepository}' -n <your-namespace>
```

### Option 2: Build Locally with Docker/Podman

```bash
# Build the image
docker build -t kserve-huggingfaceserver-modernbert:latest .

# Test locally (optional)
docker run --rm -it kserve-huggingfaceserver-modernbert:latest python -c "import transformers; print(transformers.__version__)"

# Tag for your registry
docker tag kserve-huggingfaceserver-modernbert:latest quay.io/your-username/kserve-huggingfaceserver-modernbert:latest

# Push to registry
docker push quay.io/your-username/kserve-huggingfaceserver-modernbert:latest
```

## How to Use

### Step 1: Create a ServingRuntime

Create a custom ServingRuntime that uses your built image:

```yaml
apiVersion: serving.kserve.io/v1alpha1
kind: ServingRuntime
metadata:
  name: huggingface-modernbert-runtime
  namespace: akram-models
spec:
  annotations:
    prometheus.kserve.io/port: "8080"
    prometheus.kserve.io/path: /metrics
  supportedModelFormats:
    - name: huggingface
      version: "1"
      autoSelect: true
  containers:
    - name: kserve-container
      # Use the image from OpenShift internal registry
      image: image-registry.openshift-image-registry.svc:5000/akram-models/kserve-huggingfaceserver-modernbert:latest
      args:
        - --model_name=granite-embedding
        - --model_dir=/mnt/models
        - --task=feature-extraction
      env:
        - name: STORAGE_URI
          value: "pvc://granite-embedding-storage"
        - name: HF_TASK
          value: "feature-extraction"
        - name: HF_HOME
          value: /tmp/.cache
        - name: TRANSFORMERS_CACHE
          value: /tmp/.cache
      resources:
        limits:
          nvidia.com/gpu: "1"
          memory: 8Gi
        requests:
          nvidia.com/gpu: "1"
          memory: 4Gi
      ports:
        - containerPort: 8080
          protocol: TCP
      volumeMounts:
        - name: shm
          mountPath: /dev/shm
  volumes:
    - name: shm
      emptyDir:
        medium: Memory
        sizeLimit: 2Gi
  multiModel: false
  tolerations:
    - key: nvidia.com/gpu
      operator: Exists
      effect: NoSchedule
```

### Step 2: Create InferenceService

```yaml
apiVersion: serving.kserve.io/v1beta1
kind: InferenceService
metadata:
  name: granite-embedding-kserve
  namespace: akram-models
  annotations:
    serving.kserve.io/deploymentMode: RawDeployment
spec:
  predictor:
    model:
      modelFormat:
        name: huggingface
      runtime: huggingface-modernbert-runtime
      storageUri: pvc://granite-embedding-storage/
      resources:
        limits:
          nvidia.com/gpu: "1"
          memory: 8Gi
        requests:
          nvidia.com/gpu: "1"
          memory: 4Gi
    tolerations:
      - key: nvidia.com/gpu
        operator: Exists
        effect: NoSchedule
```

### Step 3: Deploy

```bash
# Apply the ServingRuntime
oc apply -f servingruntime-modernbert.yaml -n akram-models

# Apply the InferenceService
oc apply -f inferenceservice-granite.yaml -n akram-models

# Wait for ready
oc wait --for=condition=Ready inferenceservice/granite-embedding-kserve -n akram-models --timeout=600s

# Check status
oc get inferenceservice granite-embedding-kserve -n akram-models
```

## Verification

### Test the Deployment

```bash
# Port-forward to the service
oc port-forward svc/granite-embedding-kserve-predictor 8080:8080 -n akram-models

# Test embedding generation (in another terminal)
curl -X POST http://localhost:8080/v1/models/granite-embedding:predict \
  -H "Content-Type: application/json" \
  -d '{
    "instances": [
      {"data": "Hello world"},
      {"data": "This is a test"}
    ]
  }'
```

### Check Logs

```bash
# Get pod name
POD=$(oc get pods -n akram-models -l serving.kserve.io/inferenceservice=granite-embedding-kserve -o jsonpath='{.items[0].metadata.name}')

# Check logs
oc logs -n akram-models $POD

# Should see successful model loading without architecture errors
```

## Troubleshooting

### Build Fails with Memory Error

Increase the resource limits in `openshift-buildconfig.yaml`:

```yaml
resources:
  limits:
    cpu: "4"
    memory: 12Gi  # Increase from 8Gi
  requests:
    cpu: "2"
    memory: 6Gi   # Increase from 4Gi
```

### Image Pull Errors

If using OpenShift internal registry, ensure the namespace has pull permissions:

```bash
# Allow pulling from another namespace
oc policy add-role-to-group system:image-puller system:serviceaccounts:<target-namespace> -n <build-namespace>
```

### Pod Fails with "ModernBERT not found"

Verify the transformers version in the running pod:

```bash
POD=$(oc get pods -n akram-models -l serving.kserve.io/inferenceservice=granite-embedding-kserve -o jsonpath='{.items[0].metadata.name}')
oc exec -n akram-models $POD -- python -c "import transformers; print(transformers.__version__)"
```

Should show version >= 4.47.0

## Maintenance

### Updating Dependencies

To update to newer versions:

1. Edit `requirements.txt` with new version constraints
2. Update `Dockerfile` if needed
3. Commit and push changes
4. Rebuild:
   ```bash
   oc start-build kserve-huggingfaceserver-modernbert -n <namespace>
   ```

### Rebuilding After Updates

Builds are triggered automatically on:
- ConfigChange (BuildConfig changes)
- ImageChange (base image updates)

Manual rebuild:
```bash
oc start-build kserve-huggingfaceserver-modernbert -n <namespace> --follow
```

## Architecture Details

### Why Not Use KServe Latest?

KServe's HuggingFace server releases are tied to specific KServe versions. The latest stable KServe (v0.13.0) ships with transformers ~4.30.x. Upgrading KServe just for transformers would require:
- Upgrading entire KServe installation
- Potential breaking changes in APIs
- Coordination with RHOAI version compatibility

This custom image provides a **surgical update** - only the transformers library, maintaining KServe compatibility.

### Security Considerations

- Base image: Official KServe HuggingFace server (trusted source)
- Runs as non-root user (UID 1000) after package installation
- No additional attack surface - only library upgrades
- Uses official PyPI packages with version constraints

### Performance Impact

The upgraded dependencies should have **minimal to positive** performance impact:
- Newer PyTorch versions include optimizations
- Accelerate library improvements for model loading
- Same inference code paths as base image

## Example Models Supported

With this custom image, you can now deploy:

### Embedding Models
- IBM Granite Embedding English R2 (`ibm-granite/granite-embedding-english-r2`)
- Other ModernBERT-based embeddings

### Traditional Models (Backward Compatible)
- BERT (`bert-base-uncased`, etc.)
- RoBERTa (`roberta-base`, etc.)
- DistilBERT (`distilbert-base-uncased`, etc.)
- T5 (`t5-base`, `t5-large`, etc.)
- GPT-2 (`gpt2`, `gpt2-medium`, etc.)

## Contributing

Issues and pull requests welcome!

### Local Development

```bash
# Build locally
docker build -t kserve-hf-test .

# Run interactive shell for testing
docker run --rm -it kserve-hf-test bash

# Test transformers version
docker run --rm kserve-hf-test python -c "import transformers; print(transformers.__version__)"
```

## References

- [KServe Documentation](https://kserve.github.io/website/)
- [KServe HuggingFace Server](https://github.com/kserve/kserve/tree/master/python/huggingfaceserver)
- [Transformers ModernBERT](https://huggingface.co/docs/transformers/model_doc/modernbert)
- [IBM Granite Embedding Models](https://huggingface.co/ibm-granite)
- [OpenShift Builds](https://docs.openshift.com/container-platform/latest/cicd/builds/understanding-image-builds.html)

## License

This project extends the official KServe HuggingFace server which is licensed under Apache 2.0.
See the [KServe License](https://github.com/kserve/kserve/blob/master/LICENSE) for details.
