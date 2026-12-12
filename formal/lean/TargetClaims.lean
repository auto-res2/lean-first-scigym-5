import Declarations
/-! ターゲット主張。T0 がメインの主張。どの C と T も、引数は記録（record）だけで、観測した値は記録から取る。
- C は、ML研究の信頼性条件の定義に、この研究の引数を渡した命題。定義は、信頼性条件の行（R）の「かつ」。
- T は、C と T の「かつ」。T0 から分けていくと、どの枝も C にたどり着く。 -/
open MlReliabilityConditions

/-! ## 記録から観測した値を取る -/

-- 関数 f の呼び出しの戻り値（並びは要素に分けたもの）を、呼び出しの順に並べたもの
def returnedOf (record : Record) (f : String) : List ObservedValue := (record.callsOf f).flatMap (·.returned)

-- 関数 f の呼び出しの、戻り値の最初の要素を、呼び出しの順に並べたもの
def firstReturnedOf (record : Record) (f : String) : List ObservedValue := (record.callsOf f).filterMap (·.returned.head?)

-- 関数 f が書いたファイルを、呼び出しの順に並べたもの
def writtenOf (record : Record) (f : String) : List ObservedValue := (record.callsOf f).flatMap (·.writes)

-- 場所 l からダウンロードしたデータセットのファイル
def datasetFileOf (record : Record) (l : String) : ObservedDatasetFile := (record.datasetDownloads.find? (·.location == l)).getD default

-- 場所 l からダウンロードしたモデルのファイル
def modelFileOf (record : Record) (l : String) : ObservedFile := (record.modelDownloads.find? (·.location == l)).getD default

-- 関数 f の集計値（最初の呼び出しの戻り値の最初の要素）
def aggregateOf (record : Record) (f : String) : ObservedValue := (firstReturnedOf record f).headD default

-- 読み込んだデータセット（読み込みの関数の戻り値の行）
def dataset (record : Record) : List ObservedValue := returnedOf record loadScigym.function.name

/-! ## C（信頼性条件の定義に、この研究の引数を渡した命題） -/

-- データセット scigymSmall をダウンロードし、ファイルを得る
def C1 (record : Record) : Prop := DownloadsDataset record scigymSmall (datasetFileOf record scigymSmall.location)

-- ダウンロードしたファイルを、関数 loadScigym で読み込み、データセットを得る
def C2 (record : Record) : Prop := LoadsDataset record (datasetFileOf record scigymSmall.location) loadScigym (dataset record)

-- 計算環境 env を使用する
def C3 (record : Record) : Prop := UsesEnvironment record env

-- コードと依存ライブラリ code を使用する
def C4 (record : Record) : Prop := UsesCode record code

-- モデル model をダウンロードし、ファイルを得る
def C5 (record : Record) : Prop := DownloadsModel record model (modelFileOf record model.location)

-- 推論サーバー server で、ダウンロードしたモデルのファイルを実行する
def C6 (record : Record) : Prop := RunsInferenceServer record server (modelFileOf record model.location)

-- データセットから、関数 proposed で、提案テンプレートを用いてプロンプトを作成する
def C7 (record : Record) : Prop := CreatesPrompts record (dataset record) proposed (writtenOf record proposed.function.name)

-- 提案テンプレートで作成したプロンプトを、関数 llmP で、LLM（モデル servedModel、設定値 settings）に入力し、応答を得る
def C8 (record : Record) : Prop :=
  CallsLlm record (writtenOf record proposed.function.name) llmP servedModel settings (writtenOf record llmP.function.name)

-- 提案テンプレートで得た応答から、関数 extractP で、出力を抽出する
def C9 (record : Record) : Prop :=
  ExtractsOutputs record (writtenOf record llmP.function.name) extractP (writtenOf record extractP.function.name)

-- 提案テンプレートで得た出力と正解から、関数 steP で、STE を計算する
def C10 (record : Record) : Prop :=
  ComputesMetric record (writtenOf record extractP.function.name) (dataset record) steP (firstReturnedOf record steP.function.name)

-- 提案テンプレートで得た STE を、関数 meanP で平均する
def C11 (record : Record) : Prop :=
  Aggregates record (firstReturnedOf record steP.function.name) meanP (aggregateOf record meanP.function.name)

-- データセットから、関数 baseline で、ベースラインテンプレートを用いてプロンプトを作成する
def C12 (record : Record) : Prop := CreatesPrompts record (dataset record) baseline (writtenOf record baseline.function.name)

-- ベースラインテンプレートで作成したプロンプトを、関数 llmB で、LLM（モデル servedModel、設定値 settings）に入力し、応答を得る
def C13 (record : Record) : Prop :=
  CallsLlm record (writtenOf record baseline.function.name) llmB servedModel settings (writtenOf record llmB.function.name)

-- ベースラインテンプレートで得た応答から、関数 extractB で、出力を抽出する
def C14 (record : Record) : Prop :=
  ExtractsOutputs record (writtenOf record llmB.function.name) extractB (writtenOf record extractB.function.name)

-- ベースラインテンプレートで得た出力と正解から、関数 steB で、STE を計算する
def C15 (record : Record) : Prop :=
  ComputesMetric record (writtenOf record extractB.function.name) (dataset record) steB (firstReturnedOf record steB.function.name)

-- ベースラインテンプレートで得た STE を、関数 meanB で平均する
def C16 (record : Record) : Prop :=
  Aggregates record (firstReturnedOf record steB.function.name) meanB (aggregateOf record meanB.function.name)

-- 文献 scigymPaper を取得する
def C17 (record : Record) : Prop := RetrievesLiterature record scigymPaper

-- 文献 scigymPaper の記載 steDefinition（STE の定義）を参照する
def C18 (record : Record) : Prop := RefersToEntry record scigymPaper steDefinition

-- 文献 scigymPaper の記載 scigymSmallDefinition（SciGym-small の定義）を参照する
def C19 (record : Record) : Prop := RefersToEntry record scigymPaper scigymSmallDefinition

/-! ## T（C と T の「かつ」） -/

-- データセット scigymSmall をダウンロードしてファイルを得て、そのファイルを関数 loadScigym で読み込み、データセットを得る
def T1 (record : Record) : Prop := C1 record ∧ C2 record

-- 計算環境 env と、コードと依存ライブラリ code を使用し、モデル model をダウンロードしてファイルを得て、推論サーバー server でそのモデルを実行する
def T2 (record : Record) : Prop := C3 record ∧ C4 record ∧ C5 record ∧ C6 record

-- 提案テンプレートを用いてプロンプトを作成し、LLM に入力して応答を得て、出力を抽出し、STE を計算して平均する
def T3 (record : Record) : Prop := C7 record ∧ C8 record ∧ C9 record ∧ C10 record ∧ C11 record

-- ベースラインテンプレートを用いてプロンプトを作成し、LLM に入力して応答を得て、出力を抽出し、STE を計算して平均する
def T4 (record : Record) : Prop := C12 record ∧ C13 record ∧ C14 record ∧ C15 record ∧ C16 record

-- 文献 scigymPaper を取得し、その記載 steDefinition（STE の定義）と scigymSmallDefinition（SciGym-small の定義）を参照する
def T5 (record : Record) : Prop := C17 record ∧ C18 record ∧ C19 record

-- 提案テンプレートの STE の平均と、ベースラインテンプレートの STE の平均を得て、前者は後者より小さい
def T6 (record : Record) : Prop :=
  C11 record ∧ C16 record
  ∧ ∃ x ∈ (aggregateOf record meanP.function.name).number.toList, ∃ y ∈ (aggregateOf record meanB.function.name).number.toList, x < y

-- SciGym-small において、提案テンプレートの STE の平均は、ベースラインテンプレートの STE の平均より小さい
def T0 (record : Record) : Prop := T1 record ∧ T2 record ∧ T3 record ∧ T4 record ∧ T5 record ∧ T6 record
