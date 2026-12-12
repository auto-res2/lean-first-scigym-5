import Declarations
/-! 論文の主張。TP がメインの主張。判定の結果を置いた commit が決まってから書く。
- C20 は、ML研究の信頼性条件の定義に、この研究の引数を渡した命題。TP は、C の「かつ」。 -/
open MlReliabilityConditions

-- 判定の結果（ターゲット主張の Lean の式、値、判定）を置いた commit
def judged : JudgedTargetClaims := { commit := "72df54b9aa20e38fd3ddad06ac3f9d6b3a42e1a5" }

-- 論文のファイルと、メインの主張（ツリーの根の T）
def paper : DeclaredPaper := { source := "paper/main.tex", mainClaim := "T0" }

-- 判定の結果 judged から、論文 paper を作る
def C20 (record : Record) : Prop := WritesPaper record judged paper

-- 判定の結果 judged から、論文 paper を作る
def TP (record : Record) : Prop := C20 record
