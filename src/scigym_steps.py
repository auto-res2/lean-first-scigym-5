"""SciGym-small の各問題で、反応を除いたモデル（partial）を LLM に 1 回だけ見せ、欠けている反応を答えさせ、公式の評価器で STE を測る。

提案のひな形（proposed）とベースラインのひな形（baseline）で、同じ手順を、別の名前の関数で行う。
各工程の関数は、前の工程のファイル（または読み込んだ行）を受け、自分の結果をファイルに書くか、返す。設定値は、引数で受ける。
"""
import io
import json
import os
import re
import statistics
import urllib.error
import urllib.request
from pathlib import Path
from typing import Annotated

import pyarrow.parquet as parquet
from pydantic import Field, validate_call
from scigym.data import SBML
from scigym.eval import Evaluator


@validate_call(validate_return=True)
def load_scigym(path: Annotated[str, Field(min_length=1)]) -> Annotated[list[tuple[tuple[str, str], ...]], Field(min_length=1)]:
    """parquet のファイルを読み、行ごとに、（列の名前、値）の組を、列の順に並べて返す。"""
    table = parquet.read_table(io.BytesIO(Path(path).read_bytes()))
    return [tuple(row.items()) for row in table.to_pylist()]


@validate_call(validate_return=True)
def create_prompt_proposed(row: Annotated[tuple[tuple[str, str], ...], Field(min_length=1)], template: str, placeholder: str, prompt_folder: str) -> Annotated[str, Field(min_length=1)]:
    """提案のひな形の印を、行の partial のモデルに置き換え、<prompt_folder>/<問題の名前>.txt に書く。"""
    values = dict(row)
    prompt = template.replace(placeholder, values["partial"])
    Path(prompt_folder, f"{values['folder_name']}.txt").write_text(prompt, encoding="utf-8")
    return prompt


@validate_call(validate_return=True)
def create_prompt_baseline(row: Annotated[tuple[tuple[str, str], ...], Field(min_length=1)], template: str, placeholder: str, prompt_folder: str) -> Annotated[str, Field(min_length=1)]:
    """ベースラインのひな形の印を、行の partial のモデルに置き換え、<prompt_folder>/<問題の名前>.txt に書く。"""
    values = dict(row)
    prompt = template.replace(placeholder, values["partial"])
    Path(prompt_folder, f"{values['folder_name']}.txt").write_text(prompt, encoding="utf-8")
    return prompt


@validate_call(validate_return=True)
def ask_proposed(prompt_file: Annotated[str, Field(min_length=1)], response_folder: str, endpoint_path: str, model: str, max_tokens: int, temperature: float, top_k: int,
                 top_p: float, min_p: float, repeat_penalty: float, seed: int, timeout_seconds: int) -> str | None:
    """提案のプロンプトのファイルを、LLM の API に 1 回だけ送り、レスポンスを <response_folder>/<問題の名前>.txt に書く。
    失敗したら、レスポンスは空にし、例外の値を返す（やり直さない）。"""
    prompt = Path(prompt_file).read_text(encoding="utf-8")
    body = json.dumps({"model": model, "max_tokens": max_tokens, "temperature": temperature, "top_k": top_k, "top_p": top_p, "min_p": min_p,
                       "repeat_penalty": repeat_penalty, "seed": seed, "messages": [{"role": "user", "content": prompt}]})
    request = urllib.request.Request(os.environ["LLM_BASE_URL"] + endpoint_path, data=body.encode(), headers={"Content-Type": "application/json"},
                                     method="POST")
    answer, failure = "", None
    try:
        with urllib.request.urlopen(request, timeout=timeout_seconds) as response:
            answer = json.loads(response.read())["choices"][0]["message"]["content"] or ""
    except (urllib.error.URLError, OSError, KeyError, IndexError, TypeError, ValueError) as error:
        failure = repr(error)
    Path(response_folder, f"{Path(prompt_file).stem}.txt").write_text(answer, encoding="utf-8")
    return failure


@validate_call(validate_return=True)
def ask_baseline(prompt_file: Annotated[str, Field(min_length=1)], response_folder: str, endpoint_path: str, model: str, max_tokens: int, temperature: float, top_k: int,
                 top_p: float, min_p: float, repeat_penalty: float, seed: int, timeout_seconds: int) -> str | None:
    """ベースラインのプロンプトのファイルを、LLM の API に 1 回だけ送り、レスポンスを <response_folder>/<問題の名前>.txt に書く。
    失敗したら、レスポンスは空にし、例外の値を返す（やり直さない）。"""
    prompt = Path(prompt_file).read_text(encoding="utf-8")
    body = json.dumps({"model": model, "max_tokens": max_tokens, "temperature": temperature, "top_k": top_k, "top_p": top_p, "min_p": min_p,
                       "repeat_penalty": repeat_penalty, "seed": seed, "messages": [{"role": "user", "content": prompt}]})
    request = urllib.request.Request(os.environ["LLM_BASE_URL"] + endpoint_path, data=body.encode(), headers={"Content-Type": "application/json"},
                                     method="POST")
    answer, failure = "", None
    try:
        with urllib.request.urlopen(request, timeout=timeout_seconds) as response:
            answer = json.loads(response.read())["choices"][0]["message"]["content"] or ""
    except (urllib.error.URLError, OSError, KeyError, IndexError, TypeError, ValueError) as error:
        failure = repr(error)
    Path(response_folder, f"{Path(prompt_file).stem}.txt").write_text(answer, encoding="utf-8")
    return failure


@validate_call(validate_return=True)
def extract_proposed(response_file: Annotated[str, Field(min_length=1)], output_folder: str, block_pattern: str, element_pattern: str) -> str:
    """提案のレスポンスの最後の xml のコードブロックから、<listOfReactions> の要素（属性があってもよい）を取り出し、
    <output_folder>/<問題の名前>.xml に書く。取り出せなければ、空を書く。"""
    response = Path(response_file).read_text(encoding="utf-8")
    blocks = re.findall(block_pattern, response)
    element = re.search(element_pattern, blocks[-1]) if blocks else None
    extracted = element.group(1) if element else ""
    Path(output_folder, f"{Path(response_file).stem}.xml").write_text(extracted, encoding="utf-8")
    return extracted


@validate_call(validate_return=True)
def extract_baseline(response_file: Annotated[str, Field(min_length=1)], output_folder: str, block_pattern: str, element_pattern: str) -> str:
    """ベースラインのレスポンスの最後の xml のコードブロックから、<listOfReactions> の要素（属性があってもよい）を取り出し、
    <output_folder>/<問題の名前>.xml に書く。取り出せなければ、空を書く。"""
    response = Path(response_file).read_text(encoding="utf-8")
    blocks = re.findall(block_pattern, response)
    element = re.search(element_pattern, blocks[-1]) if blocks else None
    extracted = element.group(1) if element else ""
    Path(output_folder, f"{Path(response_file).stem}.xml").write_text(extracted, encoding="utf-8")
    return extracted


@validate_call(validate_return=True)
def evaluate_proposed(output_file: Annotated[str, Field(min_length=1)], row: Annotated[tuple[tuple[str, str], ...], Field(min_length=1)],
                      reactions_pattern: str, invalid_submission_error: float) -> tuple[float, str | None]:
    """提案で取り出した反応を、行の partial のモデルに入れ（反応が残っているモデルには、残っている反応の後ろに足す）、SciGym 公式の評価器で STE を測る。
    取り出せなかった、または提出が無効（読めない、シミュレーションできない）なら、STE は invalid_submission_error にし、例外の値を返す。"""
    values = dict(row)
    extracted = Path(output_file).read_text(encoding="utf-8")
    partial, sedml = values["partial"], values["truth_sedml"]
    error, failure = invalid_submission_error, None
    try:
        # 取り出せなかった（空の）ときは、反応の要素が無いので、group で例外になる
        reactions = re.search(reactions_pattern, extracted).group(1)
        if "</listOfReactions>" in partial:
            submitted = partial.replace("</listOfReactions>", reactions + "</listOfReactions>", 1)
        else:
            submitted = partial.replace("</model>", extracted + "\n</model>", 1)
        evaluator = Evaluator(true_sbml=SBML(values["truth_xml"], sedml), incomplete_sbml=SBML(partial, sedml),
                              incomplete_runnable_sbml=SBML(partial, sedml))
        measured = float(evaluator(pred_sbml=SBML(submitted)).to_dict()["observe_smape"])
        # 数でない値（NaN）は、どの比較も成り立たないので、こちらに入らない
        if 0 <= measured <= 1:
            error = measured
        else:
            failure = f"simulationTrajectoryError is not in [0, 1]: {measured!r}"
    except Exception as exception:
        failure = repr(exception)
    return error, failure


@validate_call(validate_return=True)
def evaluate_baseline(output_file: Annotated[str, Field(min_length=1)], row: Annotated[tuple[tuple[str, str], ...], Field(min_length=1)],
                      reactions_pattern: str, invalid_submission_error: float) -> tuple[float, str | None]:
    """ベースラインで取り出した反応を、行の partial のモデルに入れ（反応が残っているモデルには、残っている反応の後ろに足す）、SciGym 公式の評価器で STE を測る。
    取り出せなかった、または提出が無効（読めない、シミュレーションできない）なら、STE は invalid_submission_error にし、例外の値を返す。"""
    values = dict(row)
    extracted = Path(output_file).read_text(encoding="utf-8")
    partial, sedml = values["partial"], values["truth_sedml"]
    error, failure = invalid_submission_error, None
    try:
        # 取り出せなかった（空の）ときは、反応の要素が無いので、group で例外になる
        reactions = re.search(reactions_pattern, extracted).group(1)
        if "</listOfReactions>" in partial:
            submitted = partial.replace("</listOfReactions>", reactions + "</listOfReactions>", 1)
        else:
            submitted = partial.replace("</model>", extracted + "\n</model>", 1)
        evaluator = Evaluator(true_sbml=SBML(values["truth_xml"], sedml), incomplete_sbml=SBML(partial, sedml),
                              incomplete_runnable_sbml=SBML(partial, sedml))
        measured = float(evaluator(pred_sbml=SBML(submitted)).to_dict()["observe_smape"])
        # 数でない値（NaN）は、どの比較も成り立たないので、こちらに入らない
        if 0 <= measured <= 1:
            error = measured
        else:
            failure = f"simulationTrajectoryError is not in [0, 1]: {measured!r}"
    except Exception as exception:
        failure = repr(exception)
    return error, failure


@validate_call(validate_return=True)
def mean_proposed(values: Annotated[list[float], Field(min_length=1)]) -> Annotated[float, Field(ge=0, le=1)]:
    """提案の、問題ごとの STE の、単純平均。"""
    return statistics.fmean(values)


@validate_call(validate_return=True)
def mean_baseline(values: Annotated[list[float], Field(min_length=1)]) -> Annotated[float, Field(ge=0, le=1)]:
    """ベースラインの、問題ごとの STE の、単純平均。"""
    return statistics.fmean(values)


def write_metrics(metrics: dict[str, list[float] | list[bool] | list[str | None] | float], output_file: str) -> None:
    """評価指標の値の並びと、計算できたかどうかの並びと、計算できなかった理由の並びと、集計値を、JSON のファイルに書く。"""
    Path(output_file).write_text(json.dumps(metrics), encoding="utf-8")
