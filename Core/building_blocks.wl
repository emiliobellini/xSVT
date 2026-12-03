(* Notebook component definitions: source, split, result tensor, symmetry partners. *)

xSVTUtilities`components[ChristoffelCDP] := {
	{ChristoffelCD[\[Alpha],-\[Mu],-\[Nu]], {\[Alpha]->a,\[Mu]->b,\[Nu]->c}, ChristoffelCDP[a,-b,-c], {}},
	{ChristoffelCD[\[Alpha],-\[Mu],-\[Nu]], {\[Alpha]->a,\[Mu]->b,\[Nu]->i}, ChristoffelCDP[a,-b,-i], {{ChristoffelCDP[a,-i,-b], 1}}},
	{ChristoffelCD[\[Alpha],-\[Mu],-\[Nu]], {\[Alpha]->a,\[Mu]->i,\[Nu]->j}, ChristoffelCDP[a,-i,-j], {}},
	{ChristoffelCD[\[Alpha],-\[Mu],-\[Nu]], {\[Alpha]->i,\[Mu]->a,\[Nu]->b}, ChristoffelCDP[i,-a,-b], {}},
	{ChristoffelCD[\[Alpha],-\[Mu],-\[Nu]], {\[Alpha]->i,\[Mu]->a,\[Nu]->j}, ChristoffelCDP[i,-a,-j], {{ChristoffelCDP[i,-j,-a], 1}}},
	{ChristoffelCD[\[Alpha],-\[Mu],-\[Nu]], {\[Alpha]->i,\[Mu]->j,\[Nu]->k}, ChristoffelCDP[i,-j,-k], {}}
};

xSVTUtilities`components[RiemannCDP] := {
	{RiemannCD[-\[Mu],-\[Nu],-\[Alpha],-\[Beta]], {\[Mu]->a,\[Nu]->b,\[Alpha]->c,\[Beta]->d}, RiemannCDP[-a,-b,-c,-d], {}},
	{RiemannCD[-\[Mu],-\[Nu],-\[Alpha],-\[Beta]], {\[Mu]->a,\[Nu]->b,\[Alpha]->c,\[Beta]->i}, RiemannCDP[-a,-b,-c,-i], {{RiemannCDP[-a,-b,-i,-c], -1}, {RiemannCDP[-c,-i,-a,-b], 1}, {RiemannCDP[-i,-c,-a,-b], -1}}},
	{RiemannCD[-\[Mu],-\[Nu],-\[Alpha],-\[Beta]], {\[Mu]->a,\[Nu]->i,\[Alpha]->b,\[Beta]->j}, RiemannCDP[-a,-i,-b,-j], {{RiemannCDP[-a,-i,-j,-b], -1}, {RiemannCDP[-i,-a,-b,-j], -1}, {RiemannCDP[-i,-a,-j,-b], 1}}},
	{RiemannCD[-\[Mu],-\[Nu],-\[Alpha],-\[Beta]], {\[Mu]->a,\[Nu]->b,\[Alpha]->i,\[Beta]->j}, RiemannCDP[-a,-b,-i,-j], {{RiemannCDP[-i,-j,-a,-b], 1}}},
	{RiemannCD[-\[Mu],-\[Nu],-\[Alpha],-\[Beta]], {\[Mu]->a,\[Nu]->i,\[Alpha]->j,\[Beta]->k}, RiemannCDP[-a,-i,-j,-k], {{RiemannCDP[-i,-a,-j,-k], -1}, {RiemannCDP[-j,-k,-a,-i], 1}, {RiemannCDP[-j,-k,-i,-a], -1}}},
	{RiemannCD[-\[Mu],-\[Nu],-\[Alpha],-\[Beta]], {\[Mu]->i,\[Nu]->j,\[Alpha]->k,\[Beta]->l}, RiemannCDP[-i,-j,-k,-l], {}}
};

xSVTUtilities`components[RicciCDP] := {
	{metricg[\[Alpha],\[Beta]] RiemannCDP[-\[Alpha],-\[Mu],-\[Beta],-\[Nu]], {\[Mu]->a,\[Nu]->b}, RicciCDP[-a,-b], {}},
	{metricg[\[Alpha],\[Beta]] RiemannCDP[-\[Alpha],-\[Mu],-\[Beta],-\[Nu]], {\[Mu]->a,\[Nu]->i}, RicciCDP[-a,-i], {{RicciCDP[-i,-a], 1}}},
	{metricg[\[Alpha],\[Beta]] RiemannCDP[-\[Alpha],-\[Mu],-\[Beta],-\[Nu]], {\[Mu]->i,\[Nu]->j}, RicciCDP[-i,-j], {}}
};

xSVTUtilities`components[RicciScalarCDP] := {
	{metricg[\[Mu],\[Nu]] RicciCDP[-\[Mu],-\[Nu]], {}, RicciScalarCDP[], {}}
};

xSVTUtilities`components[piX] := {
	{Xcov[] // XcovToScalarcov, {}, piX[], {}}
};

xSVTUtilities`components[ddpi] := {
	{CD[-\[Mu]]@CD[-\[Nu]]@scalarcov[], {\[Mu]->a,\[Nu]->b}, ddpi[-a,-b], {}},
	{CD[-\[Mu]]@CD[-\[Nu]]@scalarcov[], {\[Mu]->a,\[Nu]->i}, ddpi[-a,-i], {{ddpi[-i,-a], 1}}},
	{CD[-\[Mu]]@CD[-\[Nu]]@scalarcov[], {\[Mu]->i,\[Nu]->j}, ddpi[-i,-j], {}}
};

xSVTUtilities`components[pi1] := {
	{ddpi[-\[Mu],\[Mu]], {}, pi1[], {}}
};

xSVTUtilities`components[pi2] := {
	{ddpi[-\[Mu],-\[Nu]] ddpi[\[Mu],\[Nu]], {}, pi2[], {}}
};

xSVTUtilities`components[pi3] := {
	{ddpi[-\[Beta],\[Alpha]] ddpi[-\[Eta],\[Beta]] ddpi[\[Eta],-\[Alpha]], {}, pi3[], {}}
};

xSVTUtilities`components[pi4] := {
	{RicciCDP[-\[Mu],-\[Nu]] ddpi[\[Nu],\[Mu]], {}, pi4[], {}}
};

xSVTUtilities`components[pi5] := {
	{RiemannCDP[-\[Alpha],-\[Beta],-\[Mu],-\[Nu]] CD[\[Alpha]]@scalarcov[] CD[\[Mu]]@scalarcov[] ddpi[\[Nu],\[Beta]], {}, pi5[], {}}
};

xSVTUtilities`components[pi6] := {
	{RicciCDP[-\[Alpha],-\[Beta]] CD[\[Alpha]]@scalarcov[] CD[\[Beta]]@scalarcov[], {}, pi6[], {}}
};

xSVTUtilities`components[pi7] := {
	{CD[-\[Alpha]]@scalarcov[] CD[-\[Beta]]@scalarcov[] ddpi[\[Beta],\[Alpha]], {}, pi7[], {}}
};

xSVTUtilities`components[pi8] := {
	{RicciCDP[-\[Alpha],-\[Beta]] CD[\[Alpha]]@scalarcov[] CD[-\[Eta]]@scalarcov[] ddpi[\[Eta],\[Beta]], {}, pi8[], {}}
};

xSVTUtilities`components[pi9] := {
	{CD[-\[Alpha]]@scalarcov[] CD[-\[Beta]]@scalarcov[] ddpi[-\[Eta],\[Alpha]] ddpi[\[Eta],\[Beta]], {}, pi9[], {}}
};

xSVTUtilities`components[pi10] := {
	{CD[-\[Alpha]]@scalarcov[] CD[-\[Beta]]@scalarcov[] ddpi[-\[Eta],\[Alpha]] ddpi[-\[Lambda],\[Beta]] ddpi[\[Lambda],\[Eta]], {}, pi10[], {}}
};
xSVTUtilities`geometry = {ChristoffelCDP, RiemannCDP, RicciCDP, RicciScalarCDP};
xSVTUtilities`scalarBlocks = Switch[$Theory,
 "STLH", {piX, ddpi, pi1, pi2, pi6, pi7, pi9},
 "STH", {piX, ddpi, pi1, pi2, pi3, pi4, pi5, pi6, pi7, pi9, pi10},
 "STBH" | "ALL", {piX, ddpi, pi1, pi2, pi3, pi4, pi5, pi6, pi7, pi8, pi9, pi10},
 _, {}];
xSVTUtilities`declareBlocks[] := Module[{tensor, perturbed, order, head},
 Do[
  If[!xTensorQ[head],
   tensor = Switch[head,
    ChristoffelCDP, ChristoffelCDP[\[Alpha],-\[Mu],-\[Nu]],
    RiemannCDP, RiemannCDP[-\[Mu],-\[Nu],-\[Alpha],-\[Beta]],
    RicciCDP, RicciCDP[-\[Mu],-\[Nu]],
    ddpi, ddpi[-\[Mu],-\[Nu]],
    _, head[]];
   perturbed = Symbol["Global`pert" <> SymbolName[head]];
   With[{t = tensor, pt = perturbed @@ Prepend[List @@ tensor, LI[order]]},
    DefTensor[t, {M1,M3,M4}]; DefTensorPerturbation[pt, t, {M1,M3,M4}]]],
  {head, Join[xSVTUtilities`geometry, xSVTUtilities`scalarBlocks]}]
];
xSVTUtilities`abbreviate[expr_] := Module[{tmp = ContractMetric[expr]},
 If[MemberQ[xSVTUtilities`scalarBlocks, piX], tmp=tmp//.MakeRule[{CD[-\[Alpha]]@scalarcov[] CD[\[Alpha]]@scalarcov[],-2 piX[]},MetricOn->All]];
 tmp=tmp//.RicciScalarCD[]:>RicciScalarCDP[];
 If[MemberQ[xSVTUtilities`scalarBlocks, pi1], tmp=tmp//.MakeRule[{CD[-\[Mu]]@CD[\[Mu]]@scalarcov[],pi1[]},MetricOn->All]];
 If[MemberQ[xSVTUtilities`scalarBlocks, pi2], tmp=tmp//.MakeRule[{CD[-\[Mu]]@CD[-\[Nu]]@scalarcov[] CD[\[Mu]]@CD[\[Nu]]@scalarcov[],pi2[]},MetricOn->All]];
 If[MemberQ[xSVTUtilities`scalarBlocks, pi3], tmp=tmp//.MakeRule[{CD[-\[Beta]]@CD[\[Alpha]]@scalarcov[] CD[-\[Eta]]@CD[\[Beta]]@scalarcov[] CD[\[Eta]]@CD[-\[Alpha]]@scalarcov[],pi3[]},MetricOn->All]];
 If[MemberQ[xSVTUtilities`scalarBlocks, pi4], tmp=tmp//.MakeRule[{RicciCD[-\[Mu],-\[Nu]] CD[\[Nu]]@CD[\[Mu]]@scalarcov[],pi4[]},MetricOn->All]];
 If[MemberQ[xSVTUtilities`scalarBlocks, pi5], tmp=tmp//.MakeRule[{RiemannCD[-\[Alpha],-\[Beta],-\[Mu],-\[Nu]] CD[\[Alpha]]@scalarcov[] CD[\[Mu]]@scalarcov[] CD[\[Nu]]@CD[\[Beta]]@scalarcov[],pi5[]},MetricOn->All]];
 If[MemberQ[xSVTUtilities`scalarBlocks, pi6], tmp=tmp//.MakeRule[{RicciCD[-\[Alpha],-\[Beta]] CD[\[Alpha]]@scalarcov[] CD[\[Beta]]@scalarcov[],pi6[]},MetricOn->All]];
 If[MemberQ[xSVTUtilities`scalarBlocks, pi7], tmp=tmp//.MakeRule[{CD[-\[Alpha]]@scalarcov[] CD[-\[Beta]]@scalarcov[] CD[\[Beta]]@CD[\[Alpha]]@scalarcov[],pi7[]},MetricOn->All]];
 If[MemberQ[xSVTUtilities`scalarBlocks, pi8], tmp=tmp//.MakeRule[{RicciCD[-\[Alpha],-\[Beta]] CD[\[Alpha]]@scalarcov[] CD[-\[Eta]]@scalarcov[] CD[\[Eta]]@CD[\[Beta]]@scalarcov[],pi8[]},MetricOn->All]];
 If[MemberQ[xSVTUtilities`scalarBlocks, pi9], tmp=tmp//.MakeRule[{CD[-\[Alpha]]@scalarcov[] CD[-\[Beta]]@scalarcov[] CD[-\[Eta]]@CD[\[Alpha]]@scalarcov[] CD[\[Eta]]@CD[\[Beta]]@scalarcov[],pi9[]},MetricOn->All]];
 If[MemberQ[xSVTUtilities`scalarBlocks, pi10], tmp=tmp//.MakeRule[{CD[-\[Alpha]]@scalarcov[] CD[-\[Beta]]@scalarcov[] CD[-\[Eta]]@CD[\[Alpha]]@scalarcov[] CD[-\[Lambda]]@CD[\[Beta]]@scalarcov[] CD[\[Lambda]]@CD[\[Eta]]@scalarcov[],pi10[]},MetricOn->All]];
 tmp=tmp//.RicciCD[\[Mu]_,\[Nu]_]:>RicciCDP[\[Mu],\[Nu]];
 tmp=tmp//.RiemannCD[\[Mu]_,\[Nu]_,\[Alpha]_,\[Beta]_]:>RiemannCDP[\[Mu],\[Nu],\[Alpha],\[Beta]];
 If[xSVTUtilities`scalarBlocks =!= {}, tmp=tmp//.CD[\[Mu]_]@CD[\[Nu]_]@scalarcov[]:>ddpi[\[Mu],\[Nu]]];
 SeparateMetric[]@ToCanonical[tmp]
];
