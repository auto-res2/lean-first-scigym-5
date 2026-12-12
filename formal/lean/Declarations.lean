import Lean.Data.Json
import MlReliabilityConditions
import SpecificationTemplate
/-! この研究の宣言。値と仕様 S は、実験の前に、すべて決める。
SciGym-small の各問題で、反応を除いたモデル（partial）を LLM に 1 回だけ見せて欠けている反応を答えさせ、公式の評価器で STE を測る。
提案のひな形と、ベースラインのひな形で、同じ手順を行う。 -/
open MlReliabilityConditions

-- 実行する実験コードの commit
def declaredCommit : String := "66e29e17a3b1f8477cba65a79c3f5f54aa08d0b1"

-- 文字の値の、JSON の表記（宣言した関数の引数の値）
def json (s : String) : String := (Lean.Json.str s).compress

namespace Specifications

/-- 提案のひな形。ベースラインのひな形に、反応の要素の説明と、別のモデルでの答えの例を足したもの。 -/
def PROPOSED_TEMPLATE : String := "The following SBML model is incomplete: reactions were removed from a biological system.\nPropose the missing reactions, with kinetic laws, using only the species, compartments, and parameters already defined in the model\n(you may define local parameters inside a kinetic law).\n\nAnswer with one SBML <listOfReactions> element, in the same SBML level and version as the model, inside a single ```xml code block.\nEvery reaction needs the attributes id, reversible and fast, a <listOfReactants> and/or a <listOfProducts>\nwhose <speciesReference> elements name species of the model, and a <kineticLaw> with a MathML <math> element.\nExample of the answer format, for another model with species A and B and parameter k0:\n\n```xml\n<listOfReactions>\n<reaction id=\"r0\" reversible=\"false\" fast=\"false\"><listOfReactants><speciesReference species=\"A\" stoichiometry=\"1\" constant=\"true\"/></listOfReactants><listOfProducts><speciesReference species=\"B\" stoichiometry=\"1\" constant=\"true\"/></listOfProducts><kineticLaw><math xmlns=\"http://www.w3.org/1998/Math/MathML\"><apply><times/><ci>k0</ci><ci>A</ci></apply></math></kineticLaw></reaction>\n</listOfReactions>\n```\n\n```xml\n{partial_model}\n```"

/-- ベースラインのひな形。 -/
def BASELINE_TEMPLATE : String := "The following SBML model is incomplete: reactions were removed from a biological system.\nPropose the missing reactions, with kinetic laws, using only the species, compartments, and parameters already defined in the model\n(you may define local parameters inside a kinetic law).\n\nAnswer with one SBML <listOfReactions> element, in the same SBML level and version as the model, inside a single ```xml code block.\n\n```xml\n{partial_model}\n```"

/-- ひな形の中の、partial のモデルを入れる印。 -/
def PLACEHOLDER : String := "{partial_model}"

/-- レスポンスの xml のコードブロックの正規表現。 -/
def BLOCK_PATTERN : String := "(?s)```xml\\s*\\n(.*?)```"

/-- コードブロックの中の、<listOfReactions> の要素の正規表現。 -/
def ELEMENT_PATTERN : String := "(?s)(<listOfReactions\\b[^>]*>.*</listOfReactions>)"

/-- <listOfReactions> の要素の中身の正規表現。 -/
def REACTIONS_PATTERN : String := "(?s)<listOfReactions\\b[^>]*>(.*)</listOfReactions>"

-- ライブラリの部品。`Library.` の後ろが、ライブラリでの名前。型だけを書き、中身は書かない。
/-- ライブラリの部品。パスのファイルを、バイト列として読む。 -/
axiom Library.pathlib.Path.read_bytes : String → ByteArray

/-- メモリ上のバイト列のファイル。 -/
axiom Library.io.BytesIO : Type

/-- ライブラリの部品。バイト列から、メモリ上のファイルを作る。 -/
axiom Library.io.BytesIO.__init__ : ByteArray → Library.io.BytesIO

/-- parquet の表。 -/
axiom Library.pyarrow.Table : Type

/-- ライブラリの部品。parquet のファイルを、表として読む。 -/
axiom Library.pyarrow.parquet.read_table : Library.io.BytesIO → Library.pyarrow.Table

/-- ライブラリの部品。表を、行ごとの（列の名前、値）の並びにする。 -/
axiom Library.pyarrow.Table.to_pylist : Library.pyarrow.Table → List (List (String × String))

/-- ライブラリの部品。文の中の、ある文字の並びを、すべて別の文字の並びに置き換える。 -/
axiom Library.builtins.str.replace : String → String → String → String

/-- ライブラリの部品。パスのファイルを、文として読む。 -/
axiom Library.pathlib.Path.read_text : String → String

/-- HTTP のリクエスト。 -/
axiom Library.urllib.request.Request : Type

/-- ライブラリの部品。送り先の URL と、本文（JSON の文）から、リクエストを作る。 -/
axiom Library.urllib.request.Request.__init__ : String → String → Library.urllib.request.Request

/-- ライブラリの部品。リクエストを送り、待つ時間（秒）の中で、レスポンスの本文を受け取る。失敗か時間切れなら、例外。 -/
axiom Library.urllib.request.urlopen : Library.urllib.request.Request → ℕ → Except String String

/-- ライブラリの部品。JSON の文を、値にする。 -/
axiom Library.json.loads : String → Lean.Json

/-- ライブラリの部品。正規表現に一致した部分（グループがあれば、グループ）を、すべて返す。 -/
axiom Library.re.findall : String → String → List String

/-- ライブラリの部品。正規表現に、最初に一致した部分。無ければ none。 -/
axiom Library.re.search : String → String → Option String

/-- SBML のモデル。 -/
axiom Library.scigym.data.SBML : Type

/-- ライブラリの部品。SBML の文（と、シミュレーションの設定の SED-ML の文）から、モデルを読む。読めなければ（空の文も）、例外。 -/
axiom Library.scigym.data.SBML.__init__ : String → Option String → Except String Library.scigym.data.SBML

/-- SciGym 公式の評価器。 -/
axiom Library.scigym.eval.Evaluator : Type

/-- ライブラリの部品。正解のモデル、partial のモデル、シミュレーションできる partial のモデルから、評価器を作る。 -/
axiom Library.scigym.eval.Evaluator.__init__ :
  Library.scigym.data.SBML → Library.scigym.data.SBML → Library.scigym.data.SBML → Library.scigym.eval.Evaluator

/-- ライブラリの部品。評価器で、モデルの評価指標（observe_smape が STE）を測る。シミュレーションできなければ、例外。 -/
axiom Library.scigym.eval.Evaluator.__call__ : Library.scigym.eval.Evaluator → Library.scigym.data.SBML → Except String Float

/-- ライブラリの部品。数の並びの、単純平均。 -/
axiom Library.statistics.fmean : List Float → Float

/-- 構成: データセットを読み込む。 -/
structure LoadConfiguration where
  readBytes : String → ByteArray
  wrapBytes : ByteArray → Library.io.BytesIO
  readTable : Library.io.BytesIO → Library.pyarrow.Table
  toRows : Library.pyarrow.Table → List (List (String × String))

/-- 構成: プロンプトを作る。ひな形、その中の partial のモデルを入れる印、プロンプトを書くフォルダ、置き換えの部品。 -/
structure PromptConfiguration where
  template : String
  placeholder : String
  promptFolder : String
  replace : String → String → String → String

/-- 構成: LLM に 1 回だけ聞く。レスポンスを書くフォルダ、送り先のパス（実行が渡す環境変数 LLM_BASE_URL の値の後ろ）、
モデルの名前、出力トークン数の上限、サンプリングの設定値、シード、待つ時間（秒）、読む部品と送る部品。 -/
structure AskConfiguration where
  responseFolder : String
  endpointPath : String
  model : String
  maxTokens : ℕ
  temperature : Float
  topK : ℕ
  topP : Float
  minP : Float
  repeatPenalty : Float
  seed : ℕ
  timeoutSeconds : ℕ
  readText : String → String
  makeRequest : String → String → Library.urllib.request.Request
  send : Library.urllib.request.Request → ℕ → Except String String
  parse : String → Lean.Json

/-- 構成: レスポンスから、反応の要素を取り出す。 -/
structure ExtractConfiguration where
  outputFolder : String
  blockPattern : String
  elementPattern : String
  readText : String → String
  findAll : String → String → List String
  search : String → String → Option String

/-- 構成: 公式の評価器で STE を測る。invalidSubmissionError は、無効な提出の STE。 -/
structure EvaluateConfiguration where
  reactionsPattern : String
  invalidSubmissionError : Float
  readText : String → String
  search : String → String → Option String
  replace : String → String → String → String
  readSbml : String → Option String → Except String Library.scigym.data.SBML
  makeEvaluator : Library.scigym.data.SBML → Library.scigym.data.SBML → Library.scigym.data.SBML → Library.scigym.eval.Evaluator
  trajectoryError : Library.scigym.eval.Evaluator → Library.scigym.data.SBML → Except String Float

/-- 構成: STE を、単純平均で集計する。 -/
structure MeanConfiguration where
  mean : List Float → Float

noncomputable def loadScigymSpec : Specification :=
  { Configuration := LoadConfiguration
    configuration := { readBytes := Library.pathlib.Path.read_bytes, wrapBytes := Library.io.BytesIO.__init__,
                       readTable := Library.pyarrow.parquet.read_table, toRows := Library.pyarrow.Table.to_pylist }
    Input := String                                  -- parquet のファイルのパス
    Output := List (List (String × String))          -- 行ごとの（列の名前、値）の並び。列の順
    inputRange := fun _ path => path ≠ ""
    outputRange := fun _ rows => rows ≠ []
    -- ファイルを読み、行ごとに、（列の名前、値）の組を、列の順に並べて返す
    behavior := { file := "src/scigym_steps.py", function := "load_scigym", inputs := ["path"] } }

noncomputable def createPromptProposedSpec : Specification :=
  { Configuration := PromptConfiguration
    configuration := { template := PROPOSED_TEMPLATE, placeholder := PLACEHOLDER,
                       promptFolder := "results/proposed/prompts", replace := Library.builtins.str.replace }
    Input := List (String × String)                  -- 問題の行（列の名前、値）
    Output := String                                 -- プロンプト
    inputRange := fun _ row => row ≠ []
    outputRange := fun _ prompt => prompt ≠ ""
    -- 提案のひな形の印を、行の partial のモデルに置き換える。返す値を、<promptFolder>/<問題の名前>.txt にも書く
    behavior := { file := "src/scigym_steps.py", function := "create_prompt_proposed", inputs := ["row"] } }

noncomputable def askProposedSpec : Specification :=
  { Configuration := AskConfiguration
    configuration := { responseFolder := "results/proposed/responses", endpointPath := "/chat/completions",
                       model := "Qwen3-0.6B-Q8_0", maxTokens := 4096, temperature := 0.6, topK := 20,
                       topP := 0.95, minP := 0.0, repeatPenalty := 1.0, seed := 0,
                       timeoutSeconds := 1800, readText := Library.pathlib.Path.read_text,
                       makeRequest := Library.urllib.request.Request.__init__, send := Library.urllib.request.urlopen,
                       parse := Library.json.loads }
    Input := String                                  -- プロンプトのファイルのパス
    Output := Option String                          -- 失敗したときの例外の値（種類とメッセージ）
    inputRange := fun _ promptFile => promptFile ≠ ""
    outputRange := fun _ _ => True                   -- 範囲は、言わない（明示）
    -- プロンプトのファイルを読み、利用者の発言 1 つとして、環境変数 LLM_BASE_URL の値の後ろに endpointPath を付けた所へ、1 回だけ送る。
    -- 失敗（サーバーが断る、時間切れ）なら、レスポンスの文は空にし、例外の値を返す。レスポンスの文を、<responseFolder>/<問題の名前>.txt に書く
    behavior := { file := "src/scigym_steps.py", function := "ask_proposed", inputs := ["prompt_file"] } }

noncomputable def extractProposedSpec : Specification :=
  { Configuration := ExtractConfiguration
    configuration := { outputFolder := "results/proposed/outputs", blockPattern := BLOCK_PATTERN, elementPattern := ELEMENT_PATTERN,
                       readText := Library.pathlib.Path.read_text, findAll := Library.re.findall, search := Library.re.search }
    Input := String                                  -- レスポンスのファイルのパス
    Output := String                                 -- 取り出した反応の要素。取り出せなければ、空
    inputRange := fun _ responseFile => responseFile ≠ ""
    outputRange := fun _ _ => True                   -- 範囲は、言わない（明示）
    -- レスポンスの最後の xml のコードブロックから、<listOfReactions> の要素（属性があってもよい）を取り出す。
    -- 返す値を、<outputFolder>/<問題の名前>.xml にも書く
    behavior := { file := "src/scigym_steps.py", function := "extract_proposed", inputs := ["response_file"] } }

noncomputable def evaluateProposedSpec : Specification :=
  { Configuration := EvaluateConfiguration
    configuration := { reactionsPattern := REACTIONS_PATTERN, invalidSubmissionError := 1.0,
                       readText := Library.pathlib.Path.read_text, search := Library.re.search, replace := Library.builtins.str.replace,
                       readSbml := Library.scigym.data.SBML.__init__, makeEvaluator := Library.scigym.eval.Evaluator.__init__,
                       trajectoryError := Library.scigym.eval.Evaluator.__call__ }
    Input := String × List (String × String)         -- 取り出した出力のファイルのパス、問題の行（列の名前、値）
    Output := Float × Option String                  -- STE、提出が無効なときの例外の値（種類とメッセージ）
    inputRange := fun _ (outputFile, row) => outputFile ≠ "" ∧ row ≠ []
    outputRange := fun _ result => 0 ≤ result.1 ∧ result.1 ≤ 1
    -- 取り出した反応を、行の partial のモデルに入れ（反応が残っているモデルには、残っている反応の後ろに足す）、公式の評価器で STE（observe_smape）を測る。
    -- 取り出せなかった、または提出が無効（読めない、シミュレーションできない）なら、STE は invalidSubmissionError にし、例外の値を返す。
    -- 評価器の値が 0 以上 1 以下でないときも、STE は invalidSubmissionError にし、その値を返す
    behavior := { file := "src/scigym_steps.py", function := "evaluate_proposed", inputs := ["output_file", "row"] } }

noncomputable def meanProposedSpec : Specification :=
  { Configuration := MeanConfiguration
    configuration := { mean := Library.statistics.fmean }
    Input := List Float                              -- 問題ごとの STE の並び
    Output := Float                                  -- STE の単純平均
    inputRange := fun _ values => values ≠ []
    outputRange := fun _ result => 0 ≤ result ∧ result ≤ 1
    -- 問題ごとの STE の単純平均
    behavior := { file := "src/scigym_steps.py", function := "mean_proposed", inputs := ["values"] } }

noncomputable def createPromptBaselineSpec : Specification :=
  { Configuration := PromptConfiguration
    configuration := { template := BASELINE_TEMPLATE, placeholder := PLACEHOLDER,
                       promptFolder := "results/baseline/prompts", replace := Library.builtins.str.replace }
    Input := List (String × String)                  -- 問題の行（列の名前、値）
    Output := String                                 -- プロンプト
    inputRange := fun _ row => row ≠ []
    outputRange := fun _ prompt => prompt ≠ ""
    -- ベースラインのひな形の印を、行の partial のモデルに置き換える。返す値を、<promptFolder>/<問題の名前>.txt にも書く
    behavior := { file := "src/scigym_steps.py", function := "create_prompt_baseline", inputs := ["row"] } }

noncomputable def askBaselineSpec : Specification :=
  { Configuration := AskConfiguration
    configuration := { responseFolder := "results/baseline/responses", endpointPath := "/chat/completions",
                       model := "Qwen3-0.6B-Q8_0", maxTokens := 4096, temperature := 0.6, topK := 20,
                       topP := 0.95, minP := 0.0, repeatPenalty := 1.0, seed := 0,
                       timeoutSeconds := 1800, readText := Library.pathlib.Path.read_text,
                       makeRequest := Library.urllib.request.Request.__init__, send := Library.urllib.request.urlopen,
                       parse := Library.json.loads }
    Input := String                                  -- プロンプトのファイルのパス
    Output := Option String                          -- 失敗したときの例外の値（種類とメッセージ）
    inputRange := fun _ promptFile => promptFile ≠ ""
    outputRange := fun _ _ => True                   -- 範囲は、言わない（明示）
    -- プロンプトのファイルを読み、利用者の発言 1 つとして、環境変数 LLM_BASE_URL の値の後ろに endpointPath を付けた所へ、1 回だけ送る。
    -- 失敗（サーバーが断る、時間切れ）なら、レスポンスの文は空にし、例外の値を返す。レスポンスの文を、<responseFolder>/<問題の名前>.txt に書く
    behavior := { file := "src/scigym_steps.py", function := "ask_baseline", inputs := ["prompt_file"] } }

noncomputable def extractBaselineSpec : Specification :=
  { Configuration := ExtractConfiguration
    configuration := { outputFolder := "results/baseline/outputs", blockPattern := BLOCK_PATTERN, elementPattern := ELEMENT_PATTERN,
                       readText := Library.pathlib.Path.read_text, findAll := Library.re.findall, search := Library.re.search }
    Input := String                                  -- レスポンスのファイルのパス
    Output := String                                 -- 取り出した反応の要素。取り出せなければ、空
    inputRange := fun _ responseFile => responseFile ≠ ""
    outputRange := fun _ _ => True                   -- 範囲は、言わない（明示）
    -- レスポンスの最後の xml のコードブロックから、<listOfReactions> の要素（属性があってもよい）を取り出す。
    -- 返す値を、<outputFolder>/<問題の名前>.xml にも書く
    behavior := { file := "src/scigym_steps.py", function := "extract_baseline", inputs := ["response_file"] } }

noncomputable def evaluateBaselineSpec : Specification :=
  { Configuration := EvaluateConfiguration
    configuration := { reactionsPattern := REACTIONS_PATTERN, invalidSubmissionError := 1.0,
                       readText := Library.pathlib.Path.read_text, search := Library.re.search, replace := Library.builtins.str.replace,
                       readSbml := Library.scigym.data.SBML.__init__, makeEvaluator := Library.scigym.eval.Evaluator.__init__,
                       trajectoryError := Library.scigym.eval.Evaluator.__call__ }
    Input := String × List (String × String)         -- 取り出した出力のファイルのパス、問題の行（列の名前、値）
    Output := Float × Option String                  -- STE、提出が無効なときの例外の値（種類とメッセージ）
    inputRange := fun _ (outputFile, row) => outputFile ≠ "" ∧ row ≠ []
    outputRange := fun _ result => 0 ≤ result.1 ∧ result.1 ≤ 1
    -- 取り出した反応を、行の partial のモデルに入れ（反応が残っているモデルには、残っている反応の後ろに足す）、公式の評価器で STE（observe_smape）を測る。
    -- 取り出せなかった、または提出が無効（読めない、シミュレーションできない）なら、STE は invalidSubmissionError にし、例外の値を返す。
    -- 評価器の値が 0 以上 1 以下でないときも、STE は invalidSubmissionError にし、その値を返す
    behavior := { file := "src/scigym_steps.py", function := "evaluate_baseline", inputs := ["output_file", "row"] } }

noncomputable def meanBaselineSpec : Specification :=
  { Configuration := MeanConfiguration
    configuration := { mean := Library.statistics.fmean }
    Input := List Float                              -- 問題ごとの STE の並び
    Output := Float                                  -- STE の単純平均
    inputRange := fun _ values => values ≠ []
    outputRange := fun _ result => 0 ≤ result ∧ result ≤ 1
    -- 問題ごとの STE の単純平均
    behavior := { file := "src/scigym_steps.py", function := "mean_baseline", inputs := ["values"] } }

end Specifications

-- SciGym-small の、問題と正解のデータセット（HuggingFace の h4duan/scigym-sbml の small）
def scigymSmall : DeclaredDataset :=
  { name := "scigym-small"
    location := "https://huggingface.co/datasets/h4duan/scigym-sbml/resolve/dbb10c12a33427e8e05ebbac66de690c65b6acae/data/small-00000-of-00001.parquet"
    checksum := "7e7e33afd953a6eedb8a43548c4a41ab1b9077b5c7f729484aae6a9aa41e5b76"
    fields := [⟨"folder_name", "string", 137, []⟩, ⟨"truth_xml", "string", 137, []⟩, ⟨"partial", "string", 137, []⟩,
               ⟨"truth_sedml", "string", 137, []⟩] }

-- データセットを読み込む関数。正解（truth_xml、truth_sedml）は、同じ行にある。テストデータは、データセットの場所
def loadScigym : DeclaredLoad :=
  { function := { name := "scigym_steps.load_scigym", specification := "loadScigymSpec", settings := [("path", json "data/small.parquet")] }
    callCount := 1
    features := ["folder_name", "partial"]
    targets := ["truth_xml", "truth_sedml"]
    answerFile := none
    evaluationFunctions := ["scigym_steps.evaluate_proposed", "scigym_steps.evaluate_baseline"]
    testData := { locations := ["https://huggingface.co/datasets/h4duan/scigym-sbml/resolve/dbb10c12a33427e8e05ebbac66de690c65b6acae/data/small-00000-of-00001.parquet"], rowHashes := [] } }

-- LLM のモデル（HuggingFace の Qwen/Qwen3-0.6B-GGUF の Qwen3-0.6B-Q8_0.gguf）
def model : DeclaredModel :=
  { location := "https://huggingface.co/Qwen/Qwen3-0.6B-GGUF/resolve/23749fefcc72300e3a2ad315e1317431b06b590a/Qwen3-0.6B-Q8_0.gguf"
    checksum := "9465e63a22add5354d9bb4b99e90117043c7124007664907259bd16d043bb031" }

-- 計算環境（GitHub Actions の ubicloud-standard-8）
def env : DeclaredHardwareAndOs :=
  { environment := {
        osName := "Ubuntu"
        osVersion := "24.04"
        kernelRelease := "6.14.0-1017-azure"
        cpuModel := "AMD Ryzen 9 7950X3D 16-Core Processor"
        cpuArchitecture := "x86_64"
        physicalCoreCount := 4
        logicalCpuCount := 8
        memoryGibibytes := 32
        gpuNames := []
        nodeCount := 1 }
    memoryUsageLimitMebibytes := 4096
    parallelism := { threadCount := 8, processCount := 4, gpuCount := 0 } }

-- コードと依存ライブラリ（uv.lock のとおり）
def code : DeclaredCode :=
  { language := "CPython 3.12.3"
    dependencies := [
    ("aiohappyeyeballs", "2.7.1"),
    ("aiohttp", "3.14.5"),
    ("aiosignal", "1.4.0"),
    ("annotated-types", "0.8.0"),
    ("anthropic", "0.49.0"),
    ("antimony", "3.3.0"),
    ("antlr4-python3-runtime", "4.13.1"),
    ("anyio", "4.16.0"),
    ("appdirs", "1.4.4"),
    ("asttokens", "3.0.2"),
    ("attrs", "26.1.0"),
    ("certifi", "2026.11.20"),
    ("cffi", "2.1.1"),
    ("charset-normalizer", "3.5.3"),
    ("click", "8.5.1"),
    ("cloudpickle", "3.1.3"),
    ("colorama", "0.4.6"),
    ("comm", "0.2.3"),
    ("contourpy", "1.4.0"),
    ("copasi-petab-importer", "1.0.7"),
    ("copasi_basico", "0.83"),
    ("cryptography", "51.0.1"),
    ("cycler", "0.12.1"),
    ("datasets", "3.6.0"),
    ("debugpy", "1.8.22"),
    ("deprecation", "2.1.0"),
    ("dill", "0.3.8"),
    ("distro", "1.9.0"),
    ("executing", "2.3.0"),
    ("filelock", "4.5.1"),
    ("fonttools", "4.69.1"),
    ("frozenlist", "1.8.0"),
    ("fsspec", "2025.3.0"),
    ("google-auth", "2.63.5"),
    ("google-genai", "1.10.0"),
    ("h11", "0.16.0"),
    ("hf-xet", "1.8.2"),
    ("httpcore", "1.0.9"),
    ("httpcore2", "2.18.1"),
    ("httpx", "0.29.0"),
    ("httpx2", "2.18.1"),
    ("huggingface_hub", "2.7.0"),
    ("idna", "3.22"),
    ("iniconfig", "2.3.1"),
    ("ipykernel", "7.4.0"),
    ("ipython", "9.19.1"),
    ("ipython_pygments_lexers", "1.2.0"),
    ("jedi", "0.20.2"),
    ("jinja2", "3.1.6"),
    ("jiter", "0.19.0"),
    ("joblib", "1.6.0"),
    ("jsonschema", "4.26.0"),
    ("jsonschema-specifications", "2025.9.1"),
    ("jupyter_client", "8.10.0"),
    ("jupyter_core", "5.9.1"),
    ("kiwisolver", "1.5.1"),
    ("libroadrunner", "2.8.0"),
    ("lxml", "6.2.1"),
    ("markupsafe", "3.0.4"),
    ("matplotlib", "3.10.1"),
    ("matplotlib-inline", "0.2.2"),
    ("mpmath", "1.3.0"),
    ("multidict", "7.2.1"),
    ("multiprocess", "0.70.16"),
    ("narwhals", "2.31.0"),
    ("nest-asyncio2", "1.7.4"),
    ("networkx", "3.4.2"),
    ("nltk", "3.9.1"),
    ("numpy", "2.5.5"),
    ("omegaconf", "1.4.1"),
    ("openai", "1.69.0"),
    ("packaging", "26.4"),
    ("pandas", "3.1.2"),
    ("parso", "0.8.8"),
    ("petab", "0.5.0"),
    ("pexpect", "4.9.0"),
    ("phrasedml", "1.3.0"),
    ("pillow", "13.0.0"),
    ("platformdirs", "4.14.10"),
    ("plotly", "7.2.0"),
    ("pluggy", "1.7.0"),
    ("prompt_toolkit", "3.0.53"),
    ("propcache", "0.5.4"),
    ("psutil", "7.2.2"),
    ("ptyprocess", "0.7.0"),
    ("pure_eval", "0.2.4"),
    ("pyarrow", "26.0.1"),
    ("pyasn1", "0.6.5"),
    ("pyasn1_modules", "0.4.2"),
    ("pycparser", "3.12"),
    ("pydantic", "2.14.4"),
    ("pydantic_core", "2.50.5"),
    ("pygments", "2.21.0"),
    ("pygraphviz", "2.0.4"),
    ("pyparsing", "3.3.3"),
    ("pytest", "9.2.0"),
    ("python-copasi", "4.49.313"),
    ("python-dateutil", "4.0.0"),
    ("python-dotenv", "1.1.0"),
    ("python-libcombine", "0.2.20"),
    ("python-libnuml", "1.1.8"),
    ("python-libsbml", "5.20.4"),
    ("python-libsedml", "2.0.34"),
    ("pyyaml", "6.0.4"),
    ("pyzmq", "27.3.0"),
    ("referencing", "0.37.0"),
    ("regex", "2026.12.10"),
    ("requests", "2.34.2"),
    ("rpds-py", "2026.9.1"),
    ("rrplugins", "2.8.0"),
    ("scigym", "0.0.1"),
    ("scipy", "1.18.1"),
    ("seaborn", "0.13.2"),
    ("six", "1.17.0"),
    ("sniffio", "1.3.1"),
    ("stack-data", "0.6.3"),
    ("sympy", "1.14.0"),
    ("tabulate", "0.9.0"),
    ("tellurium", "2.2.10"),
    ("tornado", "6.6.2"),
    ("tqdm", "4.66.3"),
    ("traitlets", "5.16.1"),
    ("truststore", "0.10.5"),
    ("typing-inspection", "0.4.5"),
    ("typing_extensions", "4.16.0"),
    ("tzdata", "2026.6"),
    ("urllib3", "2.8.0"),
    ("wcwidth", "0.9.6"),
    ("websockets", "15.0.1"),
    ("xxhash", "4.1.0"),
    ("yarl", "1.25.1"),
    ("zss", "1.2.0")]
    gitDependencies := [["scigym", "https://github.com/h4duan/SciGym", "88a7b93609e35b6ecb4eb343d816d6ff09256c6a"]]
    setupCommand := ["uv", "sync", "--frozen", "--python", "3.12"]
    command := [".venv/bin/python", "src/run_experiment.py"]
    environmentVariables := [("CUDA_VISIBLE_DEVICES", ""), ("LLM_BASE_URL", "http://127.0.0.1:18080/v1"), ("MKL_NUM_THREADS", "8"), ("OMP_NUM_THREADS", "8"), ("OPENBLAS_NUM_THREADS", "8")] }

-- 推論サーバー（llama.cpp の b12977 のリリースの配布物）。chat template は、モデルのファイルにあるもの
def server : DeclaredInferenceServer :=
  { archiveChecksum := "59087e9af2e630a53bc41949c297b69a34d8c2b5aa6b60e1aa1fe11804d0a76b"
    command := ["server/llama-b12977/llama-server", "-m", "models/Qwen3-0.6B-Q8_0.gguf", "-a", "Qwen3-0.6B-Q8_0", "--host", "127.0.0.1", "--port", "18081", "-t", "6", "-np", "1", "-c", "8192", "--no-context-shift", "--no-cache-prompt", "-v"]
    parallelism := { threadCount := 32, processCount := 1, gpuCount := 0 }
    memoryUsageLimitMebibytes := 8192
    contextLength := 8192
    concurrentRequestCount := 1
    chatTemplateChecksum := "57f1fd00f0013a2be96aa79b857391f27e23df5b5f847072b524c897e24d0361"
    thinking := true }

-- リクエストに書くモデルの名前
def servedModel : String := "Qwen3-0.6B-Q8_0"

-- LLM の設定値。request は、リクエストの設定（名前の順）。sampling は、推論サーバーが応答で返したサンプリングの設定値
-- （温度、top-k、top-p、min-p、繰り返しのペナルティ、サンプラーの並び）。serverVersion は、推論サーバーが返した版
def settings : DeclaredLlmSettings :=
  { request := [("max_tokens", "4096"), ("min_p", "0.0"), ("model", "\"Qwen3-0.6B-Q8_0\""), ("repeat_penalty", "1.0"), ("seed", "0"), ("temperature", "0.6"), ("top_k", "20"), ("top_p", "0.95")]
    sampling := ["0.6000000238418579", "20", "0.949999988079071", "0.0", "1.0", "[\"penalties\", \"dry\", \"top_n_sigma\", \"top_k\", \"typ_p\", \"top_p\", \"min_p\", \"xtc\", \"temperature\"]"]
    seed := some 0
    serverVersion := some "b12977-1579b0254" }

-- 提案のひな形で、プロンプトを作る関数
def proposed : DeclaredPromptCreation :=
  { function := { name := "scigym_steps.create_prompt_proposed", specification := "createPromptProposedSpec",
                  settings := [("template", json Specifications.PROPOSED_TEMPLATE), ("placeholder", json Specifications.PLACEHOLDER),
                               ("prompt_folder", json "results/proposed/prompts")] }
    promptWrites := { folder := "results/proposed/prompts", functions := [("scigym_steps.create_prompt_proposed", 137)] }
    template := some { template := Specifications.PROPOSED_TEMPLATE, placeholder := Specifications.PLACEHOLDER } }

-- 提案の枝で、LLM を呼ぶ関数
def llmP : DeclaredLlmCall :=
  { function := { name := "scigym_steps.ask_proposed", specification := "askProposedSpec",
                  settings := [("response_folder", json "results/proposed/responses"),
                  ("endpoint_path", json "/chat/completions"),
                  ("model", json "Qwen3-0.6B-Q8_0"),
                  ("max_tokens", "4096"),
                  ("temperature", "0.6"),
                  ("top_k", "20"),
                  ("top_p", "0.95"),
                  ("min_p", "0.0"),
                  ("repeat_penalty", "1.0"),
                  ("seed", "0"),
                  ("timeout_seconds", "1800")] }
    promptReads := { folder := "results/proposed/prompts", functions := [("scigym_steps.ask_proposed", 137)] }
    responseWrites := { folder := "results/proposed/responses", functions := [("scigym_steps.ask_proposed", 137)] }
    endpoint := "http://127.0.0.1:18081/v1/chat/completions"
    connections := [("127.0.0.1", 18080)]
    requestCount := 137 }

-- 提案の枝で、レスポンスから出力（反応の要素）を取り出す関数
def extractP : DeclaredExtract :=
  { function := { name := "scigym_steps.extract_proposed", specification := "extractProposedSpec",
                  settings := [("output_folder", json "results/proposed/outputs"), ("block_pattern", json Specifications.BLOCK_PATTERN),
                               ("element_pattern", json Specifications.ELEMENT_PATTERN)] }
    responseReads := { folder := "results/proposed/responses", functions := [("scigym_steps.extract_proposed", 137)] }
    outputWrites := { folder := "results/proposed/outputs", functions := [("scigym_steps.extract_proposed", 137)] }
    outputCount := 137 }

-- 提案の枝で、問題ごとに STE を計算する関数
def steP : DeclaredEvaluate :=
  { function := { name := "scigym_steps.evaluate_proposed", specification := "evaluateProposedSpec",
                  settings := [("reactions_pattern", json Specifications.REACTIONS_PATTERN),
                               ("invalid_submission_error", "1.0")] }
    failedValue := 1
    output := "steProposed"
    flagOutput := "evaluatedProposed"
    outputFile := "results/metrics.json"
    outputWriters := ["scigym_steps.write_metrics"] }

-- 提案の枝の、STE の単純平均の関数
def meanP : DeclaredAggregate :=
  { function := { name := "scigym_steps.mean_proposed", specification := "meanProposedSpec", settings := [] }
    compute := fun xs => xs.sum / xs.length
    tolerance := 1 / 1000000000
    runCount := 1
    output := "meanProposed"
    outputFile := "results/metrics.json"
    outputWriters := ["scigym_steps.write_metrics"] }

-- ベースラインのひな形で、プロンプトを作る関数
def baseline : DeclaredPromptCreation :=
  { function := { name := "scigym_steps.create_prompt_baseline", specification := "createPromptBaselineSpec",
                  settings := [("template", json Specifications.BASELINE_TEMPLATE), ("placeholder", json Specifications.PLACEHOLDER),
                               ("prompt_folder", json "results/baseline/prompts")] }
    promptWrites := { folder := "results/baseline/prompts", functions := [("scigym_steps.create_prompt_baseline", 137)] }
    template := some { template := Specifications.BASELINE_TEMPLATE, placeholder := Specifications.PLACEHOLDER } }

-- ベースラインの枝で、LLM を呼ぶ関数
def llmB : DeclaredLlmCall :=
  { function := { name := "scigym_steps.ask_baseline", specification := "askBaselineSpec",
                  settings := [("response_folder", json "results/baseline/responses"),
                  ("endpoint_path", json "/chat/completions"),
                  ("model", json "Qwen3-0.6B-Q8_0"),
                  ("max_tokens", "4096"),
                  ("temperature", "0.6"),
                  ("top_k", "20"),
                  ("top_p", "0.95"),
                  ("min_p", "0.0"),
                  ("repeat_penalty", "1.0"),
                  ("seed", "0"),
                  ("timeout_seconds", "1800")] }
    promptReads := { folder := "results/baseline/prompts", functions := [("scigym_steps.ask_baseline", 137)] }
    responseWrites := { folder := "results/baseline/responses", functions := [("scigym_steps.ask_baseline", 137)] }
    endpoint := "http://127.0.0.1:18081/v1/chat/completions"
    connections := [("127.0.0.1", 18080)]
    requestCount := 137 }

-- ベースラインの枝で、レスポンスから出力（反応の要素）を取り出す関数
def extractB : DeclaredExtract :=
  { function := { name := "scigym_steps.extract_baseline", specification := "extractBaselineSpec",
                  settings := [("output_folder", json "results/baseline/outputs"), ("block_pattern", json Specifications.BLOCK_PATTERN),
                               ("element_pattern", json Specifications.ELEMENT_PATTERN)] }
    responseReads := { folder := "results/baseline/responses", functions := [("scigym_steps.extract_baseline", 137)] }
    outputWrites := { folder := "results/baseline/outputs", functions := [("scigym_steps.extract_baseline", 137)] }
    outputCount := 137 }

-- ベースラインの枝で、問題ごとに STE を計算する関数
def steB : DeclaredEvaluate :=
  { function := { name := "scigym_steps.evaluate_baseline", specification := "evaluateBaselineSpec",
                  settings := [("reactions_pattern", json Specifications.REACTIONS_PATTERN),
                               ("invalid_submission_error", "1.0")] }
    failedValue := 1
    output := "steBaseline"
    flagOutput := "evaluatedBaseline"
    outputFile := "results/metrics.json"
    outputWriters := ["scigym_steps.write_metrics"] }

-- ベースラインの枝の、STE の単純平均の関数
def meanB : DeclaredAggregate :=
  { function := { name := "scigym_steps.mean_baseline", specification := "meanBaselineSpec", settings := [] }
    compute := fun xs => xs.sum / xs.length
    tolerance := 1 / 1000000000
    runCount := 1
    output := "meanBaseline"
    outputFile := "results/metrics.json"
    outputWriters := ["scigym_steps.write_metrics"] }

-- 文献（SciGym の論文。AIRAS の検索の MCP ツールの結果から選んだ）。checksum は、原稿（arXiv の e-print）の SHA-256
def scigymPaper : DeclaredLiterature :=
  { source := "arXiv:2507.02083v2"
    checksum := "2af23d15aca263b029399b031c84ca1417f088e1cb73adb6a1dabebb105f91d7"
    givenByUser := false }

-- 文献の記載: STE（Simulation Trajectory Error）の定義
def steDefinition : DeclaredEntry :=
  { location := "arXiv:2507.02083v2/section/3-method.tex#L75-L75"
    kind := EntryKind.sentence
    content := "\\textbf{\\simulationmetric.} This metric evaluates how accurately the predicted system matches the dynamic behavior of the true system by comparing time-series trajectories of each species. We employ the Symmetric Mean Absolute Percentage Error (SMAPE)~\\citep{makridakis1993accuracy}, which normalizes errors relative to magnitude."
    meaning := ["STE（Simulation Trajectory Error）は、予測したシステムが正解のシステムの振る舞いにどれだけ合うかを、種ごとの時系列の軌道を比べて測る指標である", "STE は、SMAPE（Symmetric Mean Absolute Percentage Error）で測る"] }

-- 文献の記載: SciGym-small の定義
def scigymSmallDefinition : DeclaredEntry :=
  { location := "arXiv:2507.02083v2/section/1-intro.tex#L28-L28"
    kind := EntryKind.sentence
    content := "Based on this insight, we introduce \\ourbench{}, an agentic benchmark that evaluates LLMs' end-to-end scientific discovery abilities. We leverage 350 SBML models from BioModels \\citep{malik2020biomodels} ranging in complexity from simple linear pathways with a handful of species and reactions to sophisticated networks containing hundreds of molecular components and interactions. We release two benchmark splits: \\textit{small}, which contains 137 models with fewer than 10 reactions each, and \\textit{large}, which contains the remaining 213 models with up to 400 reactions each. Our framework operates as follows: the agent is tasked with discovering a reference system described by a biology model by analyzing data simulated from the SBML. The agent can perturb the simulated system and write Python code to analyze the resulting data. Performance is assessed by measuring correctness in topology of the graph of the true system, recovery of the reactions in the system, and percent error in data generated by a model proposed by the agent. To succeed in our tasks, the agent must excel in both experimental design and data analysis in an open-ended manner, mirroring the core competencies of human scientists."
    meaning := ["SciGym のベンチマークの small の分割は、反応が 10 個未満の 137 個のモデルから成る"] }
