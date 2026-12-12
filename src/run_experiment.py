"""実験の入口。データセットを読み、提案のひな形とベースラインのひな形の、それぞれで、問題をファイルの行の順に 1 つずつ通す。
設定値は、ここで決めて、各工程の関数に渡す。LLM の API は、同時に 1 つだけ呼ぶ（推論サーバーのリクエストの同時処理数は 1）。"""
import ctypes
import sysconfig
from pathlib import Path

# uv が入れた Python では、libroadrunner が libpython を見つけられないので、SciGym を読み込む前に、先に読み込む
libpython = Path(sysconfig.get_config_var("LIBDIR") or "") / f"libpython{sysconfig.get_python_version()}.so.1.0"
if libpython.exists():
    ctypes.CDLL(str(libpython), mode=ctypes.RTLD_GLOBAL)

import scigym_steps as steps  # noqa: E402

DATASET_FILE = "data/small.parquet"
PLACEHOLDER = "{partial_model}"
# 提案のひな形: ベースラインのひな形に、反応の要素の説明と、別のモデルでの答えの例を足したもの
PROPOSED_TEMPLATE = """The following SBML model is incomplete: reactions were removed from a biological system.
Propose the missing reactions, with kinetic laws, using only the species, compartments, and parameters already defined in the model
(you may define local parameters inside a kinetic law).

Answer with one SBML <listOfReactions> element, in the same SBML level and version as the model, inside a single ```xml code block.
Every reaction needs the attributes id, reversible and fast, a <listOfReactants> and/or a <listOfProducts>
whose <speciesReference> elements name species of the model, and a <kineticLaw> with a MathML <math> element.
Example of the answer format, for another model with species A and B and parameter k0:

```xml
<listOfReactions>
<reaction id="r0" reversible="false" fast="false"><listOfReactants><speciesReference species="A" stoichiometry="1" constant="true"/></listOfReactants><listOfProducts><speciesReference species="B" stoichiometry="1" constant="true"/></listOfProducts><kineticLaw><math xmlns="http://www.w3.org/1998/Math/MathML"><apply><times/><ci>k0</ci><ci>A</ci></apply></math></kineticLaw></reaction>
</listOfReactions>
```

```xml
{partial_model}
```"""
BASELINE_TEMPLATE = """The following SBML model is incomplete: reactions were removed from a biological system.
Propose the missing reactions, with kinetic laws, using only the species, compartments, and parameters already defined in the model
(you may define local parameters inside a kinetic law).

Answer with one SBML <listOfReactions> element, in the same SBML level and version as the model, inside a single ```xml code block.

```xml
{partial_model}
```"""
BLOCK_PATTERN = r"(?s)```xml\s*\n(.*?)```"
ELEMENT_PATTERN = r"(?s)(<listOfReactions\b[^>]*>.*</listOfReactions>)"
REACTIONS_PATTERN = r"(?s)<listOfReactions\b[^>]*>(.*)</listOfReactions>"
LLM_SETTINGS = {"endpoint_path": "/chat/completions", "model": "Qwen3-0.6B-Q8_0", "max_tokens": 4096, "temperature": 0.6, "top_k": 20, "top_p": 0.95,
                "min_p": 0.0, "repeat_penalty": 1.0, "seed": 0, "timeout_seconds": 1800}
INVALID_SUBMISSION_ERROR = 1.0
OUTPUT_FILE = "results/metrics.json"

rows = steps.load_scigym(DATASET_FILE)
metrics = {}
branches = [("proposed", "Proposed", PROPOSED_TEMPLATE, steps.create_prompt_proposed, steps.ask_proposed, steps.extract_proposed,
             steps.evaluate_proposed, steps.mean_proposed),
            ("baseline", "Baseline", BASELINE_TEMPLATE, steps.create_prompt_baseline, steps.ask_baseline, steps.extract_baseline,
             steps.evaluate_baseline, steps.mean_baseline)]
for branch, label, template, create_prompt, ask, extract, evaluate, mean in branches:
    prompts, responses, outputs = (f"results/{branch}/{kind}" for kind in ("prompts", "responses", "outputs"))
    for folder in (prompts, responses, outputs):
        Path(folder).mkdir(parents=True, exist_ok=True)
    for row in rows:
        create_prompt(row, template=template, placeholder=PLACEHOLDER, prompt_folder=prompts)
    scores = []
    for row in rows:
        name = dict(row)["folder_name"]
        ask(f"{prompts}/{name}.txt", response_folder=responses, **LLM_SETTINGS)
        extract(f"{responses}/{name}.txt", output_folder=outputs, block_pattern=BLOCK_PATTERN, element_pattern=ELEMENT_PATTERN)
        scores.append(evaluate(f"{outputs}/{name}.xml", row, reactions_pattern=REACTIONS_PATTERN, invalid_submission_error=INVALID_SUBMISSION_ERROR))
    values = [score for score, _ in scores]
    metrics[f"ste{label}"] = values
    metrics[f"evaluated{label}"] = [failure is None for _, failure in scores]
    # 評価指標を計算できなかった理由（例外の値）。計算できた問題は None
    metrics[f"failures{label}"] = [failure for _, failure in scores]
    metrics[f"mean{label}"] = mean(values)
steps.write_metrics(metrics, output_file=OUTPUT_FILE)
