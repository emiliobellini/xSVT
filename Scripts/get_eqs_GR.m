(* ::Package:: *)

(* ::Title:: *)
(*General relativity with a cosmological constant and fluid matter*)

(* ::Section:: *)
(*Setup*)

$CodeDirectory = DirectoryName[DirectoryName[ExpandFileName[$InputFileName]]];
$EquationsDirectory = FileNameJoin[{$CodeDirectory, "Equations"}] <> $PathnameSeparator;
$Theory = "GR";
$Metric = "FRW Flat";
$ScalarPertsQ = $VectorPertsQ = $TensorPertsQ = True;
$ImportDecompositionRules = "";
$ToClass = False;
$HistoryLength = 0;

Get[FileNameJoin[{$CodeDirectory, "xSVT.wl"}]];
If[!DirectoryQ[$EquationsDirectory], CreateDirectory[$EquationsDirectory]];
checkpointRoot = FileNameJoin[{$EquationsDirectory, "checkpoints", $Theory}];
SetOptions[SVTDecomposition, CheckpointDirectory -> checkpointRoot, Verbose -> True];
SetOptions[SVTExpand, CheckpointDirectory -> checkpointRoot];
writeEquation[name_String, expr_] := SVTExport[expr, ExportName -> name <> "_GR.m"];

(* ::Subsection:: *)
(*Spatial projections*)

reduce[expr_] := ReplaceDummies[SVTExpand[expr]];

vectorProjections[vector_] := Module[{gradient, divergence, laplacian},
	gradient = reduce[PD[-j]@ReplaceDummies[vector]];
	divergence = reduce[metric\[Delta][i,j] gradient];
	laplacian = reduce[metric\[Delta][j,k] PD[-k]@gradient];
	{divergence, reduce[laplacian - PD[-i]@divergence]}
];

tensorProjections[tensor_] := Module[
	{derivative, second, doubleDiv, lapTrace, lapDiv, doubleLap, vector, tt},
	derivative = reduce[PD[-k]@ReplaceDummies[tensor]];
	second = reduce[PD[-l]@derivative];
	doubleDiv = reduce[metric\[Delta][i,k] metric\[Delta][j,l] second];
	lapTrace = reduce[metric\[Delta][i,j] metric\[Delta][k,l] second];
	lapDiv = reduce[metric\[Delta][j,k] metric\[Delta][l,m] PD[-m]@second];
	doubleLap = reduce[metric\[Delta][k,l] second];
	doubleLap = reduce[metric\[Delta][k,l] PD[-k]@PD[-l]@doubleLap];
	vector = reduce[lapDiv - PD[-i]@doubleDiv];
	tt = reduce[4 doubleLap + 2 metric\[Delta][-i,-j] metric\[Delta][k,l] PD[-k]@PD[-l]@(doubleDiv - lapTrace)
		+ 2 PD[-i]@PD[-j]@(lapTrace - 3 doubleDiv)
		- 4 PD[-j]@vector - 4 PD[-i]@(vector /. i -> j)];
	{doubleDiv, reduce[3 doubleDiv - lapTrace], 4 vector, tt}
];

(* ::Subsection:: *)
(*Equation and source outputs*)

orderPrefix = {"EQfirst", "EQsec", "EQthird"};
writeProjection[number_, pt_, expr_] := Module[{label, source, linear, nonlinear},
	label = IntegerString[number];
	If[pt == 1, Return[writeEquation["EQfirst" <> label, expr]]];
	source = Symbol["Global`source" <> label] @@ Join[{LI[pt]},
		Switch[number, 5 | 6 | 10, {-i}, 7, {-i,-j}, _, {}]];
	nonlinear = expr /. field_[LI[pt], ___] :> 0;
	linear = expr /. (field_[LI[r_Integer], ___] /; 0 < r < pt) :> 0;
	writeEquation[orderPrefix[[pt]] <> label, linear - source];
	(* The legacy third-order source files use the prefix EQtource. *)
	writeEquation[If[pt == 2, "EQsource", "EQtource"] <> label, -source - nonlinear]
];

metricProjections[pt_, components_] := Module[{energy, momentum, spatial},
	energy = reduce[SubBack[-components["00"]/(2 Mpl^2)]];
	momentum = reduce[SubBack[components["0i"]/Mpl^2]];
	spatial = reduce[SubBack[components["ij"]/(2 Mpl^2)]];
	MapThread[writeEquation[orderPrefix[[pt]] <> "metric" <> #1, #2] &,
		{{"00","0i","ij"}, {energy,momentum,spatial}}];
	writeProjection[1, pt, energy];
	MapThread[writeProjection[#1, pt, #2] &, {{2,5}, vectorProjections[momentum]}];
	MapThread[writeProjection[#1, pt, #2] &, {{3,4,6,7}, tensorProjections[spatial]}]
];

matterProjections[pt_, components_] := (
	writeEquation[orderPrefix[[pt]] <> "matter0", components["0"]];
	writeEquation[orderPrefix[[pt]] <> "matteri", components["i"]];
	writeProjection[8, pt, reduce[SubBack[-components["0"]]]];
	MapThread[writeProjection[#1, pt, #2] &,
		{{9,10}, vectorProjections[reduce[SubBack[-components["i"]]]]}]
);

(* ::Subsection:: *)
(*Gauge transformations*)

gaugeEquations[pt_] := Module[
	{write, metricPert, transform, shift, transverseShift, div, shear, vec, tensor,
	 velocity, stress, stressDiv, stressLap, sigma, sigmaVec, sigmaTensor},
	write[label_, value_] := writeEquation[orderPrefix[[pt]] <> "gauge" <> label, value];
	transform[field_, split_] := GaugeTransformation[SVTPerturbation[field, pt], pertgauge, split];
	metricPert = SVTPerturbation[metricg[-\[Mu],-\[Nu]], pt];
	write["Psi", reduce[-GaugeTransformation[metricPert, pertgauge, {\[Mu]->a,\[Nu]->b}]/(2 scale[]^2)]];
	{shift, transverseShift} = vectorProjections[GaugeTransformation[metricPert, pertgauge, {\[Mu]->a,\[Nu]->i}]];
	shift = reduce[shift/scale[]^2];
	transverseShift = reduce[-transverseShift/scale[]^2];
	write["B", shift]; write["Si", transverseShift];
	{div, shear, vec, tensor} = tensorProjections[GaugeTransformation[metricPert, pertgauge, {\[Mu]->i,\[Nu]->j}]];
	write["Phi", reduce[(shear - 2 div)/(4 scale[]^2)]];
	write["E", reduce[shear/(4 scale[]^2)]];
	write["Fi", reduce[vec/(4 scale[]^2)]];
	write["Hij", reduce[tensor/(4 scale[]^2)]];

	write["Dm", reduce[transform[densitycov[], {}]/density[]]];
	write["Pm", reduce[transform[pressurecov[], {}]]];
	velocity = reduce[metric\[Delta][-i,-j] transform[velocitycov[\[Mu]], {\[Mu]->i}]] /. j -> i;
	{div, vec} = vectorProjections[velocity];
	write["Vm", reduce[scale[] div + shift]];
	write["Vmi", reduce[scale[] vec - transverseShift]];

	stress = ReplaceDummies[transform[shearcov[-\[Mu],-\[Nu]], {\[Mu]->i,\[Nu]->j}]];
	stressDiv = reduce[PD[-k]@stress];
	stressLap = reduce[metric\[Delta][k,l] PD[-l]@stressDiv];
	sigma = reduce[-metric\[Delta][i,j] stress/(density[] + pressure[])];
	sigmaVec = reduce[metric\[Delta][j,k] stressDiv/(density[] + pressure[])];
	sigmaTensor = reduce[stressLap/(density[] + pressure[])
		+ (metric\[Delta][-i,-j] metric\[Delta][k,l] PD[-k]@PD[-l]@sigma - PD[-i]@PD[-j]@sigma)/2
		- PD[-j]@sigmaVec - PD[-i]@(sigmaVec /. i -> j)];
	write["Sigmam", sigma]; write["Sigmami", sigmaVec]; write["Sigmamij", sigmaTensor]
];

(* ::Section:: *)
(*Covariant equations*)

(* ::Subsection:: *)
(*Metric variation and matter conservation*)

covariantCache = xSVTUtilities`cacheDirectory[checkpointRoot,
	{"covariant", $Theory, $Version, xSVTUtilities`coreVersion, FileHash[$InputFileName]}];
EQcovmetric = xSVTUtilities`checkpoint[covariantCache, "metric", Module[{action, variation, equation},
	action = ReplaceDummies@ToCanonical@SeparateMetric[][Lgravity + Lmatter];
	variation = ToCanonical@NoScalar@ExpandPerturbation[Perturbation[action, 1]];
	equation = -2 VarD[pertmetricg[LI[1],\[Mu],\[Nu]], CD][variation]/Sqrt[-Detmetricg[]]
		/. delta[-LI[1],LI[1]] -> 1;
	equation = ToCanonical@SeparateMetric[][Expand[equation] + EQmattertoscalar];
	equation = ToCanonical@ContractMetric@ToCanonical@SortCovDs[equation];
	equation = ToCanonical@ContractMetric@RicciToEinstein@ToCanonical@SortCovDs[equation];
	ToCanonical@SortCovDs@ContractMetric@ToCanonical@EinsteinToRicci@SeparateMetric[][equation]
]];
EQcovmatter = ToCanonical[CD[-\[Nu]]@stressenergy[-\[Mu],\[Nu]]] // SeparateMetric[];
writeEquation["EQcovmetric", EQcovmetric];
writeEquation["EQcovmatter", EQcovmatter];

(* ::Section:: *)
(*Background*)

(* ::Subsection:: *)
(*Friedmann, acceleration and continuity equations*)

metricParts = SVTDecomposition[EQcovmetric, 0];
matterParts = SVTDecomposition[EQcovmatter, 0];
EQback1 = reduce[-metricParts["00"]/scale[]^2];
EQback2 = reduce[metric\[Delta][i,j] metricParts["ij"]/(3 scale[]^2)];
EQback3 = reduce[-matterParts["0"]];
writeEquation["EQback1", EQback1];
writeEquation["EQback2", EQback2];
writeEquation["EQback3", EQback3];
Clear[metricParts, matterParts];

(* ::Subsection:: *)
(*Background substitutions*)

backgroundRules[eq_, variables_] := MapThread[
	First@Solve[#1 == 0, #2] &, {NestList[TimeDer, eq, Length[variables]-1], variables}];
hubbleRules = backgroundRules[EQback2, {primehubbleC[], pprimehubbleC[], ppprimehubbleC[], pppprimehubbleC[], ppppprimehubbleC[]}];
densityRules = backgroundRules[EQback3, {primedensity[], pprimedensity[], ppprimedensity[], pppprimedensity[], ppppprimedensity[]}];
SubBack[expr_] := Fold[ReplaceRepeated, expr,
	Join[Reverse[hubbleRules], {First@Solve[EQback1 == 0, Lambda]}, Reverse[densityRules]]];

(* ::Section:: *)
(*First order*)

(* ::Subsection:: *)
(*Metric equations and SVT projections*)

metricParts = SVTDecomposition[EQcovmetric, 1];
metricProjections[1, metricParts];
Clear[metricParts];

(* ::Subsection:: *)
(*Matter conservation and SVT projections*)

matterParts = SVTDecomposition[EQcovmatter, 1];
matterProjections[1, matterParts];
Clear[matterParts];

(* ::Subsection:: *)
(*Gauge transformations*)

gaugeEquations[1];

(* ::Section:: *)
(*Second order*)

(* ::Subsection:: *)
(*Metric equations and SVT projections*)

metricParts = SVTDecomposition[EQcovmetric, 2];
metricProjections[2, metricParts];
Clear[metricParts];

(* ::Subsection:: *)
(*Matter conservation and SVT projections*)

matterParts = SVTDecomposition[EQcovmatter, 2];
matterProjections[2, matterParts];
Clear[matterParts];

(* ::Subsection:: *)
(*Gauge transformations*)

gaugeEquations[2];

(* ::Section:: *)
(*Third order*)

(* ::Subsection:: *)
(*Metric equations and SVT projections*)

metricParts = SVTDecomposition[EQcovmetric, 3];
metricProjections[3, metricParts];
Clear[metricParts];

(* ::Subsection:: *)
(*Matter conservation and SVT projections*)

matterParts = SVTDecomposition[EQcovmatter, 3];
matterProjections[3, matterParts];
Clear[matterParts];

(* ::Subsection:: *)
(*Gauge transformations*)

gaugeEquations[3];
