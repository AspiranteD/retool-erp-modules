"""
JavaScript script validator for low-code platform deployments.

Validates JS files against platform-specific rules:
  - Template parameters in comments ({{ }} causes phantom dependencies)
  - Function returns (platform cannot clone function results)
  - Notification API usage (must use object syntax, not positional args)
  - Modal API usage (only .show()/.hide(), no .open()/.close())
  - Balanced braces and brackets
  - Naming conventions (s_ prefix for scripts, tf_ for transformers)
"""
import re
import logging
from dataclasses import dataclass, field
from pathlib import Path
from typing import List

logger = logging.getLogger(__name__)


@dataclass
class JSValidationResult:
    """Result of validating a single JS file."""
    file_path: str
    errors: List[str] = field(default_factory=list)
    warnings: List[str] = field(default_factory=list)

    @property
    def is_valid(self) -> bool:
        return len(self.errors) == 0


class JSValidator:
    """
    Validates JavaScript files for platform deployment.

    Checks:
      1. Template params in comments (phantom dependencies)
      2. Function return pattern (causes "Could not clone result")
      3. Notification positional args (fails silently)
      4. Modal .open()/.close() usage (only .show()/.hide() work)
      5. Balanced braces
      6. Naming conventions
    """

    MODAL_WRONG_METHODS = re.compile(r"\.\b(open|close|setHidden)\b\s*\(")
    NOTIFICATION_POSITIONAL = re.compile(
        r'utils\.showNotification\s*\(\s*["\']'
    )
    FUNCTION_RETURN = re.compile(r"return\s+\w+Function|return\s+function")

    def validate_content(self, content: str, filename: str = "script.js") -> JSValidationResult:
        """Validate JS content string."""
        result = JSValidationResult(file_path=filename)

        self._check_comments_with_params(content, filename, result)
        self._check_function_return(content, filename, result)
        self._check_notification_api(content, filename, result)
        self._check_modal_api(content, filename, result)
        self._check_braces(content, filename, result)
        self._check_naming(filename, result)

        return result

    def validate_file(self, file_path: Path) -> JSValidationResult:
        """Validate a JS file from disk."""
        result = JSValidationResult(file_path=str(file_path))
        try:
            content = file_path.read_text(encoding="utf-8")
        except Exception as e:
            result.errors.append(f"Could not read file: {e}")
            return result

        return self.validate_content(content, file_path.name)

    def validate_directory(self, directory: Path) -> List[JSValidationResult]:
        """Validate all .js files in a directory recursively."""
        results = []
        for js_file in sorted(directory.rglob("*.js")):
            results.append(self.validate_file(js_file))
        return results

    def _check_comments_with_params(self, content: str, filename: str, result: JSValidationResult):
        for i, line in enumerate(content.split("\n"), 1):
            stripped = line.strip()
            if stripped.startswith("//"):
                comment = stripped[2:]
                if "{{" in comment and "}}" in comment:
                    result.errors.append(
                        f"{filename}:{i}: Comment contains template params "
                        "(platform interprets as real dependencies)"
                    )

    def _check_function_return(self, content: str, filename: str, result: JSValidationResult):
        """Detect 'return functionName' pattern that causes clone errors."""
        if self.FUNCTION_RETURN.search(content):
            result.errors.append(
                f"{filename}: Returns a function reference "
                "(causes 'Could not clone result' error)"
            )

    def _check_notification_api(self, content: str, filename: str, result: JSValidationResult):
        """Detect positional args in showNotification (fails silently)."""
        if self.NOTIFICATION_POSITIONAL.search(content):
            result.errors.append(
                f"{filename}: showNotification uses positional args "
                "(must use object syntax: {{title, description, notificationType}})"
            )

    def _check_modal_api(self, content: str, filename: str, result: JSValidationResult):
        """Detect .open()/.close() on modals (only .show()/.hide() work)."""
        for match in self.MODAL_WRONG_METHODS.finditer(content):
            method = match.group(1)
            line_num = content[:match.start()].count("\n") + 1
            result.errors.append(
                f"{filename}:{line_num}: Uses .{method}() on modal "
                "(only .show() and .hide() are supported)"
            )

    def _check_braces(self, content: str, filename: str, result: JSValidationResult):
        open_b = content.count("{") - content.count("{{")
        close_b = content.count("}") - content.count("}}")
        if open_b != close_b:
            result.warnings.append(
                f"{filename}: Potentially unbalanced braces "
                f"({open_b} open, {close_b} close) - may be template params"
            )

    def _check_naming(self, filename: str, result: JSValidationResult):
        if not (filename.startswith("s_") or filename.startswith("tf_")):
            result.warnings.append(
                f"{filename}: Does not follow naming convention "
                "(should start with 's_' for scripts or 'tf_' for transformers)"
            )
