"""
SQL query validator for low-code platform deployments.

Validates SQL files against platform-specific rules:
  - Template parameter detection in comments ({{ }} in comments
    creates phantom dependencies and circular reference errors)
  - Balanced parentheses and quotes
  - SQL keyword presence
  - Naming conventions (q_ prefix)
  - Best practices (SELECT *, missing LIMIT)
  - Encoding safety (no accented characters that cause issues
    between UTF-8 and Latin1 systems)

Designed for CI/CD pipelines: returns structured results
for programmatic processing.
"""
import re
import logging
from dataclasses import dataclass, field
from pathlib import Path
from typing import List, Optional

logger = logging.getLogger(__name__)

SQL_KEYWORDS = {"SELECT", "INSERT", "UPDATE", "DELETE", "WITH", "CREATE", "ALTER"}

ACCENTED_CHARS = re.compile(r"[áéíóúñÁÉÍÓÚÑ]")


@dataclass
class ValidationResult:
    """Result of validating a single file."""
    file_path: str
    errors: List[str] = field(default_factory=list)
    warnings: List[str] = field(default_factory=list)

    @property
    def is_valid(self) -> bool:
        return len(self.errors) == 0


class SQLValidator:
    """
    Validates SQL files for platform deployment compatibility.

    Checks:
      1. Template params in comments (creates phantom dependencies)
      2. Balanced parentheses
      3. Balanced single quotes
      4. SQL keyword presence
      5. Parameter format ({{ name }} with spaces)
      6. Naming convention (q_ prefix)
      7. SELECT * usage
      8. Missing LIMIT on read queries
      9. Accented characters in comments (encoding issues)
    """

    def validate_content(self, content: str, filename: str = "query.sql") -> ValidationResult:
        """Validate SQL content string."""
        result = ValidationResult(file_path=filename)

        self._check_syntax(content, filename, result)
        self._check_comments_with_params(content, filename, result)
        self._check_param_format(content, filename, result)
        self._check_naming(filename, result)
        self._check_best_practices(content, filename, result)
        self._check_encoding(content, filename, result)

        return result

    def validate_file(self, file_path: Path) -> ValidationResult:
        """Validate a SQL file from disk."""
        result = ValidationResult(file_path=str(file_path))
        try:
            content = file_path.read_text(encoding="utf-8")
        except Exception as e:
            result.errors.append(f"Could not read file: {e}")
            return result

        return self.validate_content(content, file_path.name)

    def validate_directory(self, directory: Path) -> List[ValidationResult]:
        """Validate all .sql files in a directory recursively."""
        results = []
        for sql_file in sorted(directory.rglob("*.sql")):
            results.append(self.validate_file(sql_file))
        return results

    def _check_syntax(self, content: str, filename: str, result: ValidationResult):
        upper = content.upper()
        if content.strip() and not any(kw in upper for kw in SQL_KEYWORDS):
            result.errors.append(f"{filename}: No valid SQL keyword found")

        open_p = content.count("(")
        close_p = content.count(")")
        if open_p != close_p:
            result.errors.append(
                f"{filename}: Unbalanced parentheses ({open_p} open, {close_p} close)"
            )

        single_quotes = content.count("'") - content.count("\\'")
        if single_quotes % 2 != 0:
            result.errors.append(f"{filename}: Unbalanced single quotes")

    def _check_comments_with_params(self, content: str, filename: str, result: ValidationResult):
        """Detect {{ }} in SQL comments - creates phantom dependencies."""
        for i, line in enumerate(content.split("\n"), 1):
            if "--" in line:
                comment_part = line.split("--", 1)[1]
                if "{{" in comment_part and "}}" in comment_part:
                    result.errors.append(
                        f"{filename}:{i}: Comment contains template params "
                        "(platform interprets these as real dependencies)"
                    )

    def _check_param_format(self, content: str, filename: str, result: ValidationResult):
        """Validate {{ param }} format."""
        for match in re.finditer(r"\{\{[^}]*\}\}", content):
            param = match.group(0)
            if not re.match(r"\{\{\s*[\w.]+\s*\}\}", param):
                line_num = content[:match.start()].count("\n") + 1
                result.errors.append(
                    f"{filename}:{line_num}: Malformed parameter: {param}"
                )

    def _check_naming(self, filename: str, result: ValidationResult):
        if not filename.startswith("q_"):
            result.warnings.append(
                f"{filename}: Does not follow naming convention (should start with 'q_')"
            )

    def _check_best_practices(self, content: str, filename: str, result: ValidationResult):
        upper = content.upper()
        if re.search(r"SELECT\s+\*", content, re.IGNORECASE):
            result.warnings.append(
                f"{filename}: Uses SELECT * - consider specifying columns"
            )

        if "SELECT" in upper and "LIMIT" not in upper:
            if "INSERT" not in upper and "UPDATE" not in upper and "DELETE" not in upper:
                result.warnings.append(
                    f"{filename}: SELECT without LIMIT - consider adding for large result sets"
                )

    def _check_encoding(self, content: str, filename: str, result: ValidationResult):
        """Detect accented characters that cause encoding issues."""
        for i, line in enumerate(content.split("\n"), 1):
            if "--" in line:
                comment = line.split("--", 1)[1]
                if ACCENTED_CHARS.search(comment):
                    result.warnings.append(
                        f"{filename}:{i}: Accented characters in comment "
                        "(may cause encoding issues between UTF-8/Latin1)"
                    )
                    break


def summarize_results(results: List[ValidationResult]) -> dict:
    """Generate a summary of validation results."""
    total = len(results)
    errors = sum(len(r.errors) for r in results)
    warnings = sum(len(r.warnings) for r in results)
    passed = sum(1 for r in results if r.is_valid)

    return {
        "total_files": total,
        "passed": passed,
        "failed": total - passed,
        "total_errors": errors,
        "total_warnings": warnings,
        "all_valid": errors == 0,
    }
