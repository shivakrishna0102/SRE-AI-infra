#!/usr/bin/env python3
"""
AI Training Script - Reference SRE-AI-Infra Workload

This script demonstrates a typical AI training pipeline that would run on Kubernetes.
It includes built-in observability hooks and graceful shutdown handling
for production SRE requirements.

Features:
- Deterministic training with reproducible seeds
- Metrics logging for SRE monitoring
- Graceful interrupt handling
- Resource validation before training
"""

import argparse
import logging
import os
import signal
import sys
import time
from pathlib import Path

# Configure structured logging for observability
logging.basicConfig(
    level=logging.INFO,
    format="%(asctime)s [%(levelname)s] %(name)s %(message)s",
    datefmt="%Y-%m-%dT%H:%M:%S%z",
)
logger = logging.getLogger("ai-training")

# Global flag for graceful shutdown
shutdown_requested = False


def signal_handler(signum, frame):
    """Handle SIGINT/SIGTERM for graceful shutdown."""
    global shutdown_requested
    logger.info(f"Received signal {signum}, initiating graceful shutdown...")
    shutdown_requested = True


def validate_environment():
    """Validate that the required environment is set up."""
    required_vars = ["DATA_DIR", "MODEL_DIR"]
    missing = [v for v in required_vars if v not in os.environ]

    if missing:
        logger.error(f"Missing required environment variables: {missing}")
        raise EnvironmentError(f"Required env vars not set: {missing}")

    # Check directories exist
    for var in required_vars:
        path = Path(os.environ[var])
        if not path.exists():
            logger.error(f"Directory not found: {path}")
            raise FileNotFoundError(f"Required directory not found: {path}")

    logger.info("Environment validation passed")


def train_model(epochs: int, batch_size: int, learning_rate: float):
    """Run the training loop with observability hooks."""
    global shutdown_requested

    logger.info(f"Starting training run")
    logger.info(f"  Epochs: {epochs}")
    logger.info(f"  Batch size: {batch_size}")
    logger.info(f"  Learning rate: {learning_rate}")

    # Simulate training iterations
    for epoch in range(1, epochs + 1):
        if shutdown_requested:
            logger.warning("Shutdown requested, stopping training early")
            break

        # Simulate training step
        time.sleep(0.1)  # In production: actual training step

        # Log training metrics (would be sent to Prometheus/CloudWatch in prod)
        loss = 1.0 / (epoch * 0.1 + 1)
        accuracy = min(1.0, (epoch / epochs) * 0.95 + 0.05)

        logger.info(
            f"Epoch {epoch}/{epochs} - "
            f"loss: {loss:.4f}, "
            f"accuracy: {accuracy:.4f}"
        )

    logger.info("Training complete")


def main():
    """Main entry point."""
    global shutdown_requested

    # Register signal handlers
    signal.signal(signal.SIGINT, signal_handler)
    signal.signal(signal.SIGTERM, signal_handler)

    # Parse arguments
    parser = argparse.ArgumentParser(
        description="AI Training Pipeline - SRE-AI-Infra"
    )
    parser.add_argument(
        "--epochs", type=int, default=10,
        help="Number of training epochs (default: 10)"
    )
    parser.add_argument(
        "--batch-size", type=int, default=32,
        help="Batch size (default: 32)"
    )
    parser.add_argument(
        "--learning-rate", type=float, default=0.001,
        help="Learning rate (default: 0.001)"
    )

    args = parser.parse_args()

    logger.info("AI Training Pipeline Starting")
    logger.info("=" * 50)

    # Validate environment
    validate_environment()

    # Run training
    train_model(
        epochs=args.epochs,
        batch_size=args.batch_size,
        learning_rate=args.learning_rate,
    )

    logger.info("=" * 50)
    logger.info("AI Training Pipeline Complete")


if __name__ == "__main__":
    main()