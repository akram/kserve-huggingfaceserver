# KServe HuggingFace Server with ModernBERT Support
# Based on kserve/huggingfaceserver:v0.13.0 with updated transformers library

FROM kserve/huggingfaceserver:v0.13.0

# Switch to root to install packages
USER 0

# Upgrade transformers and related packages to support ModernBERT
# ModernBERT architecture was added in transformers 4.47.0+
RUN pip install --no-cache-dir --upgrade \
    transformers>=4.47.0 \
    torch>=2.5.0 \
    accelerate>=1.2.0 \
    sentencepiece>=0.2.0 \
    tokenizers>=0.20.0

# Verify installation
RUN python -c "import transformers; print(f'Transformers version: {transformers.__version__}')"

# Switch back to non-root user for security
USER 1000

# Default KServe entrypoint is preserved from base image
# ENTRYPOINT ["python", "-m", "kserveserver"]
