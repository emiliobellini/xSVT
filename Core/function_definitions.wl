(* ::Package:: *)

(* ::Title:: *)
(*Functions definitions*)


Options[GlobalOptionsSVT] = {
	Manifold1D -> M1,
	Manifold3D -> M3,
	Manifold4D -> M4,
	TimeVec -> timevec,
	Metric3D -> metric\[Delta],
	Metric4D -> metricg,
	KVec -> kvec,
	Verbose -> False
};

GlobalOptionsSVT[opt_, OptionsPattern[]] := Return@OptionValue@opt;


(* ::Subsection::Closed:: *)
(*Utilities*)


Begin["xSVTUtilities`"];


PrintLevel[msg_, level_:0] := Print[Row[{If[level>0,StringRepeat["-", 4*level]<>"> ",""],msg}]]


Warning[msg_, level_:0] := PrintLevel["\n\!\(\*
StyleBox[\"WARNING\",\nFontColor->RGBColor[1, 0, 0]]\)\!\(\*
StyleBox[\" \",\nFontColor->RGBColor[1, 0, 0]]\):: "<>msg<>"\n", level]


SetDefInfo[tens_, backQ_, scalQ_, vecQ_, tensQ_] := Module[
	{
	backS = "background",
	scalS = "scalar perturbation",
	vecS = "vector perturbation",
	tensS = "tensor perturbation",
	str = ""
	},
	
	If[backQ, str=backS];
	If[scalQ, str=scalS];
	If[vecQ, str=vecS];
	If[tensQ, str=tensS];
	
	DefInfo[tens] ^= {DefInfo[tens][[1]], str};
]


GetTypeTens[tens_] := Module[
	{
	backS = "background",
	scalS = "scalar perturbation",
	vecS = "vector perturbation",
	tensS = "tensor perturbation",
	type = DefInfo[tens][[2]]
	},
	
	{type===backS, type===scalS, type===vecS, type===tensS}
]


BackQ[tens_] := Module[
	{
	backS = "background",
	scalS = "scalar perturbation",
	vecS = "vector perturbation",
	tensS = "tensor perturbation",
	type = DefInfo[tens][[2]]
	},
	
	type===backS
]


ScalQ[tens_] := Module[
	{
	backS = "background",
	scalS = "scalar perturbation",
	vecS = "vector perturbation",
	tensS = "tensor perturbation",
	type = DefInfo[tens][[2]]
	},
	
	type===scalS
]


VecQ[tens_] := Module[
	{
	backS = "background",
	scalS = "scalar perturbation",
	vecS = "vector perturbation",
	tensS = "tensor perturbation",
	type = DefInfo[tens][[2]]
	},
	
	type===vecS
]


TensQ[tens_] := Module[
	{
	backS = "background",
	scalS = "scalar perturbation",
	vecS = "vector perturbation",
	tensS = "tensor perturbation",
	type = DefInfo[tens][[2]]
	},
	
	type===tensS
]


(* True if scalar or vector or tensor perturbation *)
SVTPertQ[tens_] := Module[
	{
	backS = "background",
	scalS = "scalar perturbation",
	vecS = "vector perturbation",
	tensS = "tensor perturbation",
	type = DefInfo[tens][[2]]
	},
	
	Or[type===scalS, type===vecS, type===tensS]
]


(* True for perturbation (anything that is a xAct tensor and has a Label Index LI) *)
PertQ[tens_] := Module[
	{
	head = tens
	},
	
	head = Head@Evaluate[head //.PD[__]@smth_:>smth //.CD[__]@smth_:>smth];
	xTensorQ[head] && MemberQ[SlotsOfTensor[head],xAct`xTensor`Labels]
]


ListifyExpr[expr_, method_, partlength_, collectvars_] := Module[
	{
	tmpexpr = expr,
	tmpexpr1, tmpexpr2, tmpexpr3,
	count, lengths, findperts, pos
	},

	If[Head[tmpexpr]=!=Plus, tmpexpr = Expand[tmpexpr], tmpexpr = tmpexpr];
	If[method==="All", tmpexpr = {tmpexpr}];
	If[method === "Part",
	  If[Head[tmpexpr] === Plus,
	    tmpexpr1 = List @@ tmpexpr;
	    tmpexpr1 = Partition[tmpexpr1, UpTo[partlength]];
	    tmpexpr = Total /@ tmpexpr1;,
	    tmpexpr = {tmpexpr}
	  ];
	];
	If[method==="Collect",
		tmpexpr1 = Table[0,Length[collectvars]+1];
		For[count=1,count<=Length[collectvars],count++,
			tmpexpr1[[count]] = collectvars[[count]] Coefficient[tmpexpr,collectvars[[count]]] // Expand;
			tmpexpr = tmpexpr-tmpexpr1[[count]] // Expand;
		];
		tmpexpr1[[Length[collectvars]+1]] = tmpexpr;
		lengths = Map[Length[#]&,tmpexpr1];
		If[Length[expr]!=Evaluate[lengths //.List->Plus],Print["Total length does not match the sum of the lengths!"];];
		tmpexpr = tmpexpr1;
		(* This code below is more elegant but it has a bug. If in a term of expr
		are present two variables of collectvars, this term is duplicated *)
		(*tmpexpr1 = Map[Expand[#*Coefficient[tmpexpr, #]]&,collectvars];
		tmpexpr2 = {Expand[tmpexpr-Evaluate[tmpexpr1 /.List->Plus]]};
		tmpexpr = Union[tmpexpr1,tmpexpr2];*)
	];
	If[method==="SamePerts",
		findperts[elem_]:=Module[{tmpelem},
			tmpelem = elem //.Plus->List //.Times->List;
			tmpelem = tmpelem //.Power[x_,exp_]:>Table[x,{i,exp}] //.PD[_]@obj_:>obj;
			tmpelem = tmpelem // Flatten;
			tmpelem = tmpelem*Boole[xSVTUtilities`PertQ[#]&/@tmpelem];
			tmpelem = DeleteCases[tmpelem,0];
			Head[#]&/@tmpelem
		];
		tmpexpr1 = Flatten@{Replace[tmpexpr,Plus->List,{1},Heads->True]};
		tmpexpr2 = findperts[#]&/@tmpexpr1;
		tmpexpr2 = Sort[#]&/@tmpexpr2;
		tmpexpr3 = DeleteDuplicates[tmpexpr2];
		pos=Position[tmpexpr2,#]&/@tmpexpr3;
		pos=Flatten[#]&/@pos;
		tmpexpr1 = tmpexpr1[[#]]&/@pos;
		tmpexpr = ReplaceRepeated[#,List->Plus]&/@tmpexpr1;
	];
	If[Head[tmpexpr]=!=List, tmpexpr={tmpexpr}];
	tmpexpr
]


DeListifyExpr[expr_] :=Module[
	{
	tmpexpr = expr
	},
	
	tmpexpr = tmpexpr /.List->Plus;
	tmpexpr
	]


FindOptions[useropts_, outerfun_, innerfun_] := Module[{selectedoptions},
	selectedoptions = Rule[#, _]&/@ReplaceRepeated[useropts, Rule[left_, right_]:>left];
	selectedoptions = DeleteCases[Options[outerfun], selectedoptions //.List->Alternatives];
	selectedoptions = Evaluate@FilterRules[Join[useropts, selectedoptions], Options[innerfun]];
	selectedoptions
]



FirstT[expr_, OptionsPattern[{GlobalOptionsSVT}]] := Module[
	{
	tan1pmQ = Symbol[ToString@Tangent@OptionValue@Manifold1D<>"`pmQ"],
	tan3pmQ = Symbol[ToString@Tangent@OptionValue@Manifold3D<>"`pmQ"]
	},

	expr //. PD[a_?tan1pmQ]@PD[i_?tan3pmQ]@object_ :> PD[i]@PD[a]@object
]


FirstS[expr_, OptionsPattern[{GlobalOptionsSVT}]] := Module[
	{
	tan1pmQ = Symbol[ToString@Tangent@OptionValue@Manifold1D<>"`pmQ"],
	tan3pmQ = Symbol[ToString@Tangent@OptionValue@Manifold3D<>"`pmQ"]
	},

	expr //. PD[i_?tan3pmQ]@PD[a_?tan1pmQ]@object_ :> PD[a]@PD[i]@object
]


DivFree[expr1_+expr2_] := DivFree[expr1] + DivFree[expr2]
DivFree[expr1_*expr2_] := DivFree[expr1] * DivFree[expr2]
DivFree[expr_, OptionsPattern[{GlobalOptionsSVT}]] := Module[
	{
	tan1pmQ = Symbol[ToString@Tangent@OptionValue@Manifold1D<>"`pmQ"],
	tan3 = Tangent@OptionValue@Manifold3D,
	tmp, head, idxpert, idxPD, commonidx
	},
	
	tmp = expr;
	head = Head@Evaluate[tmp //.PD[__]@smth_:>smth];
	If[xTensorQ@head && xSVTUtilities`PertQ@tmp,
		If[xSVTUtilities`VecQ@head || xSVTUtilities`TensQ@head,
			idxpert = -#&/@IndicesOf[tan3, head][tmp];
			idxPD = IndicesOf[tan3, PD][tmp];
			commonidx=Intersection[idxpert, idxPD];
			If[Length@commonidx>0, tmp=0];
		];
	];
	tmp
]


HasPlusQ[expr_] := If[Head[Expand[expr]]===Plus, True, False]


FourierTAtom[expr_, k_] := Module[{append, ispert, tmp},
	tmp = Flatten[{expr} //.Times->List];
	ispert = Boole[xSVTUtilities`PertQ[# //.PD[__]@tens_:>tens]&/@tmp];
	If[Total[ispert]>1,Print["WARNING: Careful with this! This function can not deal with the convolution of multiple functions. Use FourierT instead!"]];
	If[k===kvec,append=""];
	If[k===kvec1,append="kvec1"];
	If[k===kvec2,append="kvec2"];
	tmp = ToCanonical[expr //. PD[-i_?TangentM3`Q]@tens_ :> -I k[-i] tens, UseMetricOnVBundle -> None];
	tmp = ToCanonical[tmp //. head_[args___] /;(xSVTUtilities`PertQ[head[args]] && Not[StringMatchQ[ToString[head], RegularExpression[".*"<>append]]]) :> ToExpression[ToString[head]<>append][args], UseMetricOnVBundle -> None];
	tmp
]


FindNonCanonicalIndices[ders_, tan_][expr_] := Module[{tens, idxs, pos,count,can,downidxs,tot, tottan},
	tot={};
	pos = Position[Map[IndicesOf[#, tan][expr]&,$Tensors],IndexList[__]] // Flatten;
	tens = $Tensors[[pos]];
	For[count=1,count<=Length[tens],count++,
		idxs = IndicesOf[tens[[count]], AIndex][expr] //.IndexList->List;
		downidxs = DownIndexQ@#&/@idxs;
		can = AnyTrue[SlotsOfTensor@tens[[count]], DownIndexQ[#]&];
		pos = Position[Map[Equal[#, can]&, downidxs], False]  // Flatten;
		tot=Union[tot,idxs[[pos]]];
	];
	For[count=1,count<=Length[ders],count++,
		idxs = IndicesOf[ders[[count]], tan][expr] //.IndexList->List;
		downidxs=DownIndexQ@#&/@idxs;
		pos = Position[downidxs,False] // Flatten;
		tot = Union[tot, idxs[[pos]]];
	];
	tottan = VBundleOfIndex[#]&/@tot;
	pos = Position[Map[Equal[#, tan]&, tottan], True]  // Flatten;
	tot[[pos]]
]


mySeparateMetric[ders_, tan_][expr1_+expr2_] := mySeparateMetric[ders, tan][expr1] + mySeparateMetric[ders, tan][expr2]
mySeparateMetric[ders_, tan_][expr_] := Module[{idxs,tmp,count},
	tmp=expr;
	idxs = xSVTUtilities`FindNonCanonicalIndices[ders, tan][expr];
	For[count=1,count<=Length[idxs],count++,
		tmp = SeparateMetric[][tmp,idxs[[count]]];
	];
	tmp
]


(* Walk the summands without building a recursive chain for large expansions. *)
DivTraceFree[expr_Plus] := Map[DivTraceFree, expr]
DivTraceFree[expr_, OptionsPattern[{GlobalOptionsSVT}]] := Module[
	{
	tan3 = Tangent@OptionValue@Manifold3D,
	metric3 = OptionValue@Metric3D,
	allidx3, tmpexpr, divfree, return
	},
	
	divfree[term1_+term2_] := divfree[term1]+divfree[term2];
	divfree[term1_*term2_] := divfree[term1]*divfree[term2];
	divfree[term_] := Module[{head, idxpert, idxPD, commonidx, result},
		head = Head@Evaluate[term //.PD[__]@smth_:>smth];
		If[xTensorQ@head && xSVTUtilities`PertQ@term,
			If[xSVTUtilities`VecQ@head || xSVTUtilities`TensQ@head,
				idxpert = -#&/@IndicesOf[tan3, head][term];
				idxPD = IndicesOf[tan3, PD][term];
				commonidx=Intersection[idxpert, idxPD];
				If[Length@commonidx>0, result = 0, result = term];
			];
		];
		result
	];
	
	tmpexpr = expr // ContractMetric;
	If[tmpexpr =!= 0,
		tmpexpr = tmpexpr // divfree;
	];
	
	If[tmpexpr === 0, return = 0, return = expr];
	return
]


End[];


(* ::Subsection::Closed:: *)
(*Import/Export*)


Options[SVTExport] = {
	ExportName -> Automatic,
	ExportDirectory -> $EquationsDirectory,
	ExportSuffix -> $Theory
};

SetAttributes[SVTExport, HoldFirst];

SVTExport[expr_, OptionsPattern[]]:=Module[
	{
	name = OptionValue@ExportName,
	dir = OptionValue@ExportDirectory,
	suffix = OptionValue@ExportSuffix,
	file, success
	},

	(* Get file name *)
	If[name === Automatic,
		name = ToString@HoldForm@expr;
		If[suffix=!="",
			name = name <> "_" <> suffix;];
		name = name <> ".m";
	];
	file = dir<>name;
	
	success = Check[Export[file, Evaluate@expr], False];
	If[success=!=False, Print["Succesfully exported at "<>file]];
]


Options[SVTImport] = {
	ImportVarName -> Automatic,
	ImportDirectory -> $EquationsDirectory,
	ImportSuffix -> $Theory,
	Verbose -> True
};

SVTImport[name_, OptionsPattern[]]:=Module[
	{
	varname = OptionValue@ImportVarName,
	dir = OptionValue@ImportDirectory,
	suffix = OptionValue@ImportSuffix,
	verbose = OptionValue@Verbose,
	file, tmp, success
	},

	If[varname===Automatic,
		varname = name;
	];

	file = dir<>name;
	If[suffix=!="",
		file = file <> "_" <> suffix;
	];
	file = file <> ".m";
	
	Clear[Evaluate@varname];
	success = Check[MapThread[Set, {ToExpression[#] & /@ {varname}, Import[#] & /@ {file}}],False];
	If[success=!=False && verbose, Print["Succesfully imported "<>varname<>" from "<>file];];
]


Options[ImportEquations] = {
	ImportSuffix -> $Theory,
	ImportCovariantQ -> True,
	ImportFirstOrderQ -> True,
	ImportSecondOrderQ -> True,
	ImportThirdOrderQ -> True,
	ImportFourthOrderQ -> True
};

ImportEquations[dir_, OptionsPattern[]] := Module[
	{
	suffix = OptionValue@ImportSuffix,
	importcov = OptionValue@ImportCovariantQ,
	importfirst = OptionValue@ImportFirstOrderQ,
	importsec = OptionValue@ImportSecondOrderQ,
	importthird = OptionValue@ImportThirdOrderQ,
	importfourth = OptionValue@ImportFourthOrderQ,
	files = {},
	covstr = "cov",
	backstr = "back",
	firststr = "first",
	secstr = {"sec", "source"},
	thirdstr = {"third", "tource"},
	fourthstr = {"fourth", "fource"},
	names,
	removedfiles
	},
	
	(* All equations *)
	files = FileNames["*_"<>suffix<>".m", dir];

	(* Covariant equations *)
	If[Not@importcov,
		removedfiles = FileNames["EQ"<>covstr<>"*_"<>suffix<>".m", dir];
		files = DeleteElements[files, removedfiles];
	];

	(* First Order equations *)
	If[Not@importfirst,
		removedfiles = FileNames["EQ"<>firststr<>"*_"<>suffix<>".m", dir];
		files = DeleteElements[files, removedfiles];
	];

	(* Second Order equations *)
	If[Not@importsec,
		removedfiles = FileNames["EQ"<>secstr[[1]]<>"*_"<>suffix<>".m", dir];
		files = DeleteElements[files, removedfiles];
		removedfiles = FileNames["EQ"<>secstr[[2]]<>"*_"<>suffix<>".m", dir];
		files = DeleteElements[files, removedfiles];
	];

	(* Third Order equations *)
	If[Not@importthird,
		removedfiles = FileNames["EQ"<>thirdstr[[1]]<>"*_"<>suffix<>".m", dir];
		files = DeleteElements[files, removedfiles];
		removedfiles = FileNames["EQ"<>thirdstr[[2]]<>"*_"<>suffix<>".m", dir];
		files = DeleteElements[files, removedfiles];
	];

	(* Fourth Order equations *)
	If[Not@importfourth,
		removedfiles = FileNames["EQ"<>fourthstr[[1]]<>"*_"<>suffix<>".m", dir];
		files = DeleteElements[files, removedfiles];
		removedfiles = FileNames["EQ"<>fourthstr[[2]]<>"*_"<>suffix<>".m", dir];
		files = DeleteElements[files, removedfiles];
	];

	names = StringReplace[files, dir->""];
	names = StringReplace[names, ".m"->""];
	If[suffix==="",
		names = StringReplace[names, "_"->""];,
		names = StringSplit[#,"_"][[1]]&/@names;
	];

	SVTImport[#,
		ImportVarName -> #,
		ImportDirectory -> dir,
		ImportSuffix ->suffix,
		Verbose -> False]&/@names;
	Print["Imported equations:"];
	Print[names];
]


Options[AllEquationsNames] = {
	ImportSuffix -> $Theory
};

AllEquationsNames[dir_, OptionsPattern[]] := Module[
	{
	suffix = OptionValue@ImportSuffix,
	files = {},
	names
	},
	
	(* All equations *)
	files = FileNames["*_"<>suffix<>".m", dir];

	names = StringReplace[files, dir->""];
	names = StringReplace[names, ".m"->""];
	If[suffix==="",
		names = StringReplace[names, "_"->""];,
		names = StringSplit[#,"_"][[1]]&/@names;
	];

	names
]


(* ::Section:: *)
(*Definition and properties of tensors*)


(* ::Subsection::Closed:: *)
(*AutomaticRulesSVT*)


Options[AutomaticRulesSVT] = {
	BackgroundQ -> False,
	ScalarPertQ -> False,
	VectorPertQ -> False,
	TensorPertQ -> False
};

AutomaticRulesSVT[tensor_, opts:OptionsPattern[{AutomaticRulesSVT, GlobalOptionsSVT}]] := Module[
	{
	(** Read options **)
	verbose = OptionValue@Verbose,
	man1 = OptionValue@Manifold1D,
	man3 = OptionValue@Manifold3D,
	backQ = OptionValue@BackgroundQ,
	scalQ = OptionValue@ScalarPertQ,
	vecQ = OptionValue@VectorPertQ,
	tensQ = OptionValue@TensorPertQ,
	timevec = OptionValue@TimeVec,
	kvec = OptionValue@KVec,
	(** Additional variables **)
	tan1Q = Symbol[ToString@Tangent@OptionValue@Manifold1D<>"`Q"],
	tan3Q = Symbol[ToString@Tangent@OptionValue@Manifold3D<>"`Q"],
	tan1pmQ = Symbol[ToString@Tangent@OptionValue@Manifold1D<>"`pmQ"],
	tan3pmQ = Symbol[ToString@Tangent@OptionValue@Manifold3D<>"`pmQ"],
	tensorname, slots, idx1, order
	},

	(** Get tensor name **)
	If[Head@tensor===Symbol, tensorname=tensor, tensorname=Head@tensor];
	slots = Replace[#, Abs[x_]:>x]& /@Abs@SlotsOfTensor@tensorname;
	(** Check that the input is as expected **)
	On[Assert];
	Assert[BooleanQ@verbose];
	Assert[ManifoldQ@man1 && DimOfManifold@man1==1];
	Assert[ManifoldQ@man3 && DimOfManifold@man3==3];
	Assert[BooleanQ@backQ];
	Assert[BooleanQ@scalQ];
	Assert[BooleanQ@vecQ];
	Assert[BooleanQ@tensQ];
	Assert[Total@Boole[{backQ, scalQ, vecQ, tensQ}]<=1];
	Assert[xTensorQ@tensorname];
	Assert[xTensorQ@timevec];
	Assert[DependenciesOfTensor@timevec==={man1}];
	Assert[SlotsOfTensor@timevec==={Tangent@man1}];
	If[backQ,
		Assert[DependenciesOfTensor@tensorname==={man1}];
		Assert[slots==={}];
	];
	If[scalQ || vecQ || tensQ,
		Assert[DependenciesOfTensor@tensorname==={man1, man3}];
		If[scalQ, Assert[slots==={xAct`xTensor`Labels}]];
		If[vecQ, Assert[slots==={xAct`xTensor`Labels, Tangent@man3}]];
		If[tensQ, Assert[slots==={xAct`xTensor`Labels, Tangent@man3, Tangent@man3}]];
	];
	Off[Assert];

	(** Background **)
	If[backQ,
		AppendTo[$ListBackground, tensorname];
		AutomaticRules[#, {PD[i_?tan3pmQ]@#[] :> 0}]&/@{tensorname};
		If[StringMatchQ[ToString@tensorname, RegularExpression@"p*prime.*"],
			AutomaticRules[#, {PD[-a_?tan1Q]@#[] :> timevec[-a] ToExpression["p"<>ToString[#]<>"[]"]}]&/@{tensorname};,
			If[Not@StringMatchQ[ToString@tensorname, RegularExpression@"d*dot.*"],
				AutomaticRules[#, {PD[-a_?tan1Q]@#[] :> timevec[-a] ToExpression["prime"<>ToString[#]<>"[]"]}]&/@{tensorname};
			];
		];
	];

	(** Scalar Perturbations **)
	If[scalQ,
		AppendTo[$ListScalarPerts, tensorname];
		If[Not@$ScalarPertsQ, AutomaticRules[#, {#[LI[order_]] :> 0}]&/@{tensorname}];
	];

	(** Vector Perturbations **)
	If[vecQ,
		AppendTo[$ListVectorPerts, tensorname];
		If[Not@$VectorPertsQ, AutomaticRules[#, {#[LI[order_], i_?tan3pmQ] :> 0}]&/@{tensorname}];
		AutomaticRules[#, {
			PD[i_?tan3Q]@#[LI[order_], -i_?tan3Q] :> 0,
			PD[-i_?tan3Q]@#[LI[order_], i_?tan3Q] :> 0
		}]&/@{tensorname};
		AutomaticRules[#, {
			kvec[i_?tan3Q] #[LI[order_], -i_?tan3Q] :> 0,
			kvec[-i_?tan3Q] #[LI[order_], i_?tan3Q] :> 0
		}]&/@{tensorname};
		AutomaticRules[#, {
			kvec[i_?tan3Q] PD[a_?tan1Q]@#[LI[order_], -i_?tan3Q] :> 0,
			kvec[-i_?tan3Q] PD[a_?tan1Q]@#[LI[order_], i_?tan3Q] :> 0
		}]&/@{tensorname};
		AutomaticRules[#, {
			kvec[i_?tan3Q] PD[a_?tan1Q]@PD[b_?tan1Q]@#[LI[order_], -i_?tan3Q] :> 0,
			kvec[-i_?tan3Q] PD[a_?tan1Q]@PD[b_?tan1Q]@#[LI[order_], i_?tan3Q] :> 0
		}]&/@{tensorname};
	];

	(** Tensor Perturbations **)
	If[tensQ,
		AppendTo[$ListTensorPerts, tensorname];
		If[Not@$TensorPertsQ, AutomaticRules[#, {#[LI[order_], i_?tan3pmQ, j_?tan3pmQ] :> 0}]&/@{tensorname}];
		AutomaticRules[#, {
			#[LI[order_], i_?tan3Q, -i_?tan3Q] :> 0,
			#[LI[order_], -i_?tan3Q, i_?tan3Q] :> 0, 
			PD[i_?tan3Q]@#[LI[order_], -i_?tan3Q, j_?tan3pmQ] :> 0,
			PD[-i_?tan3Q]@#[LI[order_], i_?tan3Q, j_?tan3pmQ] :> 0, 
            PD[i_?tan3Q]@#[LI[order_], j_?tan3pmQ, -i_?tan3Q] :> 0,
            PD[-i_?tan3Q]@#[LI[order_], j_?tan3pmQ, i_?tan3Q] :> 0
        }]&/@{tensorname};
        AutomaticRules[#, {
	        kvec[i_?tan3Q] #[LI[order_], -i_?tan3Q, j_?tan3pmQ] :> 0,
	        kvec[-i_?tan3Q] #[LI[order_], i_?tan3Q, j_?tan3pmQ] :> 0, 
            kvec[i_?tan3Q] #[LI[order_], j_?tan3pmQ, -i_?tan3Q] :> 0,
            kvec[-i_?tan3Q] #[LI[order_], j_?tan3pmQ, i_?tan3Q] :> 0
        }]&/@{tensorname};
        AutomaticRules[#, {
	        kvec[i_?tan3Q] PD[a_?tan1pmQ]@#[LI[order_], -i_?tan3Q, j_?tan3pmQ] :> 0,
	        kvec[-i_?tan3Q] PD[a_?tan1pmQ]@#[LI[order_], i_?tan3Q, j_?tan3pmQ] :> 0, 
            kvec[i_?tan3Q] PD[a_?tan1pmQ]@#[LI[order_], j_?tan3pmQ, -i_?tan3Q] :> 0,
            kvec[-i_?tan3Q] PD[a_?tan1pmQ]@#[LI[order_], j_?tan3pmQ, i_?tan3Q] :> 0
        }]&/@{tensorname};
        AutomaticRules[#, {
	        kvec[i_?tan3Q] PD[a_?tan1pmQ]@PD[b_?tan1pmQ]@#[LI[order_], -i_?tan3Q, j_?tan3pmQ] :> 0,
	        kvec[-i_?tan3Q] PD[a_?tan1pmQ]@PD[b_?tan1pmQ]@#[LI[order_], i_?tan3Q, j_?tan3pmQ] :> 0, 
            kvec[i_?tan3Q] PD[a_?tan1pmQ]@PD[b_?tan1pmQ]@#[LI[order_], j_?tan3pmQ, -i_?tan3Q] :> 0,
            kvec[-i_?tan3Q] PD[a_?tan1pmQ]@PD[b_?tan1pmQ]@#[LI[order_], j_?tan3pmQ, i_?tan3Q] :> 0
        }]&/@{tensorname};
	];
	
	If[verbose,
		xSVTUtilities`PrintLevel["Defined automatic rules for "<>tensor, 1];
	]
]


(* ::Subsection::Closed:: *)
(*DefDerivedTensorsSVT*)


Options[DefDerivedTensorsSVT] = Join[{
	MaxTimeDerivatives -> 6,
	AutomaticRulesSVTQ -> True
}, Options[AutomaticRulesSVT]];

DefDerivedTensorsSVT[tensor_, opts : OptionsPattern[{DefDerivedTensorsSVT, GlobalOptionsSVT}]] := Module[
	{
	(** Read options **)
	verbose = OptionValue@Verbose,
	man1 = OptionValue@Manifold1D,
	man3 = OptionValue@Manifold3D,
	man4 = OptionValue@Manifold4D,
	maxtders = OptionValue@MaxTimeDerivatives,
	automaticQ = OptionValue@AutomaticRulesSVTQ,
	backQ = OptionValue@BackgroundQ,
	scalQ = OptionValue@ScalarPertQ,
	vecQ = OptionValue@VectorPertQ,
	tensQ = OptionValue@TensorPertQ,
	(** Additional variables **)
	tensorname, derivedtensor, basetens,
	defproperties, print, tex,
	nconfder, nphysder, iter, prefix,
	selectedoptions
	},

	(** Get tensor name **)
	If[Head@tensor===Symbol, tensorname=tensor, tensorname=Head@tensor];
	(** Check that the input is as expected **)
	On[Assert];
	Assert[BooleanQ@verbose];
	Assert[ManifoldQ@man1 && DimOfManifold@man1==1];
	Assert[ManifoldQ@man3 && DimOfManifold@man3==3];
	Assert[ManifoldQ@man4 && DimOfManifold@man4==4];
	Assert[xTensorQ@tensorname];
	Assert[IntegerQ@maxtders];
	Off[Assert];

	(** Properties of new tensor **)
	defproperties[tensin_, tensout_, printas_, texas_, autoQ_] := Module[{},
		xTensorQ[tensout] ^= True;
		DefInfo@tensout ^= DefInfo@tensin;
		xSVTUtilities`SetDefInfo[tensout, backQ, scalQ, vecQ, tensQ];
		SlotsOfTensor@tensout ^= Evaluate@SlotsOfTensor@tensin;
		SymmetryGroupOfTensor@tensout ^= Evaluate@SymmetryGroupOfTensor@tensin;
		DependenciesOfTensor@tensout ^= Evaluate@DependenciesOfTensor@tensin;
		HostsOf@tensout ^= Evaluate@HostsOf@tensin;
		If[$FrontEnd=!=Null,
			PrintAs@Evaluate@tensout ^= Evaluate[ToString[printas@PrintAs@Evaluate@tensin, StandardForm]];
			Tex@Evaluate@tensout ^= texas@tensin;
		];
		AppendTo[$Tensors, tensout];
		If[autoQ,
			selectedoptions = xSVTUtilities`FindOptions[{opts}, DefDerivedTensorsSVT, AutomaticRulesSVT];
			AutomaticRulesSVT[tensout, selectedoptions];
		];
	];

	(** Define additional tensor useful for gauge transformations **)
	If[MemberQ[DependenciesOfTensor@tensorname, man4] || MemberQ[DependenciesOfTensor@tensorname, man3],
		derivedtensor = ToExpression[ToString@tensorname<>"G"];
		print[expr_] := Overscript[expr, "~"];
		tex[expr_] := "\\tilde{"<>TexPrint[expr]<>"}";
		defproperties[tensorname, derivedtensor, print, tex, automaticQ]
	];

	(** Define time derivatives as new tensors (both conformal and prime) **)
	If[MemberQ[DependenciesOfTensor@tensorname, man1],
		nconfder = 0;
		nphysder = 0;
		(** Get number and type of time derivatives of input tensor **)
		basetens = tensorname;
		If[StringMatchQ[ToString@tensorname, RegularExpression@"p*prime.*"],
			nconfder = StringPosition[ToString@tensorname, "prime"][[1,1]];
			basetens = ToExpression@StringReplace[ToString@tensorname, RegularExpression["p*prime"]->""];
		];
		If[StringMatchQ[ToString@tensorname, RegularExpression["d*dot.*"]],
			nphysder = StringPosition[ToString@tensorname, "dot"][[1,1]];
			basetens = ToExpression@StringReplace[ToString@tensorname, RegularExpression["d*dot"]->""];
		];
		On[Assert];
		Assert[xTensorQ@basetens];
		Off[Assert];
		
		(** Do not do anything if too many derivatives **)
		If[nconfder>=maxtders || nphysder>=maxtders, Return[]];
		
		(** Do conformal derivatives if no physical ones are present **)
		If[nphysder==0,
			For[iter=nconfder+1, iter<=maxtders, iter++,
				prefix = StringJoin@Table["p", iter-nconfder];
				If[nconfder==0, prefix=StringJoin[prefix,"rime"]];
				derivedtensor = ToExpression[prefix<>ToString@tensorname];
				print[expr_] := Superscript[expr, StringJoin@Table["\[Prime]", iter]];
				tex[expr_] := TexPrint[expr]<>"^{"<>StringJoin@Table["\\prime", iter]<>"}";
				defproperties[basetens, derivedtensor, print, tex, automaticQ]
			];
		];

		(** Do physical derivatives if no conformal ones are present **)
		If[nconfder==0,
			For[iter=nphysder+1, iter<=maxtders, iter++,
				prefix = StringJoin@Table["d", iter-nphysder];
				If[nphysder==0, prefix=StringJoin[prefix,"ot"]];
				derivedtensor = ToExpression[prefix<>ToString@tensorname];
				print[expr_] := Overscript[expr, StringJoin@Table["\[Bullet]", iter]];
				tex[expr_] := "\\"<>StringJoin@Table["d", iter]<>"ot{"<>TexPrint@expr<>"}";
				defproperties[basetens, derivedtensor, print, tex, automaticQ]
			];
		];
	];

	(** Define extra tensors to deal with the Fourier transform **)
	If[MemberQ[DependenciesOfTensor@tensorname, man3],
		derivedtensor = ToExpression[ToString@tensorname<>"kvec1"];
		print[expr_] := Subscript[expr,"p"];
		tex[expr_] := TexPrint[expr]<>"\\left(\\vec{p}\\right)";
		defproperties[tensorname, derivedtensor, print, tex, automaticQ];
		derivedtensor = ToExpression[ToString@tensorname<>"kvec2"];
		print[expr_] := Subscript[expr,"q"];
		tex[expr_] := TexPrint[expr]<>"\\left(\\vec{q}\\right)";
		defproperties[tensorname, derivedtensor, print, tex, automaticQ];
	];

	If[verbose,
		xSVTUtilities`PrintLevel["Defined derived tensors for "<>ToString[tensor], 1];
	]
]


(* ::Subsection::Closed:: *)
(*DefTensorSVT*)


Options[DefTensorSVT] = Join[{
	DefDerivedTensorsSVTQ -> True,
	AutomaticRulesSVTQ -> True
}, Options[DefTensor], Options[DefDerivedTensorsSVT], Options[AutomaticRulesSVTQ]];

DefTensorSVT[tensor_, man_, opts___?OptionQ] := DefTensorSVT[tensor, man, GenSet[], opts]
DefTensorSVT[tensor_, man_, sym_, opts : OptionsPattern[{DefTensorSVT, GlobalOptionsSVT}]] := Module[
	{
	(** Read options **)
	verbose = OptionValue@Verbose,
	derivedQ = OptionValue[DefDerivedTensorsSVTQ],
	automaticQ = OptionValue[AutomaticRulesSVTQ],
	backQ = OptionValue@BackgroundQ,
	scalQ = OptionValue@ScalarPertQ,
	vecQ = OptionValue@VectorPertQ,
	tensQ = OptionValue@TensorPertQ,
	(** Additional variables **)
	tensorname, selectedoptions
	},

	(** Check that the input is as expected **)
	On[Assert];
	Assert[BooleanQ@verbose];
	Assert[ManifoldQ[#]]&/@Flatten[{man}];
	Assert[BooleanQ[derivedQ]];
	Assert[BooleanQ[automaticQ]];
	Off[Assert];

	(** Get tensor name **)
	If[Head[tensor]===Symbol, tensorname=tensor, tensorname=Head[tensor]];

	(** Define tensor **)
	selectedoptions = xSVTUtilities`FindOptions[{opts}, DefTensorSVT, DefTensor];
	DefTensor[tensor, man, sym, selectedoptions];
	xSVTUtilities`SetDefInfo[tensorname, backQ, scalQ, vecQ, tensQ];

	(** Derived tensors tensor **)
	If[derivedQ,
		selectedoptions = xSVTUtilities`FindOptions[{opts}, DefTensorSVT, DefDerivedTensorsSVT];
		DefDerivedTensorsSVT[tensorname, selectedoptions];
	];

	(** Automatic rules on tensor **)
	If[automaticQ,
		selectedoptions = xSVTUtilities`FindOptions[{opts}, DefTensorSVT, AutomaticRulesSVT];
		AutomaticRulesSVT[tensorname, selectedoptions];
	];

	If[verbose,
		xSVTUtilities`PrintLevel["Defined tensor "<>tensor, 1];
	]
]


(* ::Section:: *)
(*Manipulation of expressions*)


(* ::Subsection::Closed:: *)
(*Listify*)


Options[Listify] = {
	ListMethod   -> "All",
	PartLength   -> 1000,
	CollectVars  -> {},
	Verbose      -> False
};

Listify[fun_, expr_, args_, OptionsPattern[]] := Module[
	{
	method      = OptionValue@ListMethod,
	partlength  = OptionValue@PartLength,
	collectvars = OptionValue@CollectVars,
	verbose     = OptionValue@Verbose,
	maxlength   = 100,
	tmpexpr, x, time, lengths, dprint
	},

	(** Check that the input is as expected **)
	Assert[StringQ@method && MemberQ[{"All", "Part", "Collect", "SamePerts"}, method]];
	If[method==="Part", Assert[IntegerQ[partlength] && partlength>0]];
	If[method==="Collect", Assert[Head[collectvars]==List]];

	tmpexpr = xSVTUtilities`ListifyExpr[expr, method, partlength, collectvars];
	lengths = Map[If[Head[#]===Plus,Length[#],1]&,tmpexpr];
	If[verbose,xSVTUtilities`PrintLevel["Listify produced array with lengths: "<>ToString[lengths],1]];
	Table[
		{time, tmpexpr[[x]]} = Timing@fun[tmpexpr[[x]], Sequence@@args];
		If[verbose && Length@tmpexpr>1,
			xSVTUtilities`PrintLevel["Step "<>ToString[x]<>"/"<>ToString[Length@tmpexpr]<>" evaluated in "<>ToString[time]<>" seconds.", 1]
		];, {x, Length@tmpexpr}];
	tmpexpr = xSVTUtilities`DeListifyExpr[tmpexpr];
	
	tmpexpr
]


(* ::Subsection::Closed:: *)
(*SortRiemannIndices*)


SortRiemannIndices[expr_, cd_?CovDQ] := Module[
	{
	(** Read options **)
	tan = Tangent@ManifoldOfCovD@cd,
	(** Additional variables **)
	tmp,riem,rule
	},

	riem = GiveSymbol[Riemann,cd];
	rule = riem[-\[Alpha]_,-\[Nu]_,-\[Beta]_,-\[Mu]_]/;OrderedQ[{\[Alpha],\[Beta],\[Mu],\[Nu]}]:>-riem[-\[Alpha],-\[Beta],-\[Mu],-\[Nu]]-riem[-\[Alpha],-\[Mu],-\[Nu],-\[Beta]];
	tmp = ToCanonical[expr, UseMetricOnVBundle->{tan}];
	tmp = tmp // SeparateMetric[MetricOfCovD@cd];
	tmp = tmp /.rule;
	tmp = ToCanonical[tmp, UseMetricOnVBundle->{tan}];
	tmp
]


(* ::Subsection::Closed:: *)
(*GRToBuildingBlocks*)


Options[GRToBuildingBlocks] = {
	ToMetric -> True,
	AvoidToCanonical -> False
};

GRToBuildingBlocks[expr_, cd_?CovDQ, opts:OptionsPattern[{GRToBuildingBlocks, GlobalOptionsSVT}]] := Module[
	{
	(** Read options **)
	verbose = OptionValue@Verbose,
	tometric = OptionValue@ToMetric,
	dotocanonical = Not@OptionValue@AvoidToCanonical,
	(** Additional variables **)
	metric = MetricOfCovD@cd,
	tan = Tangent@ManifoldOfCovD@cd,
	tmp
	},

	(** Check that the input is as expected **)
	On[Assert];
	Assert[BooleanQ@verbose];
	Assert[BooleanQ@tometric];
	Off[Assert];

	If[verbose, xSVTUtilities`PrintLevel["Started GRToBuildingBlocks.", 0]];
	If[verbose, xSVTUtilities`PrintLevel["Replacing various GR tensors with Riemann tensors when possible.", 1]];
	tmp = expr // WeylToRiemann;
	tmp = tmp // EinsteinToRicci;
	tmp = tmp // NoScalar // Expand;
	If[dotocanonical,
		tmp = ToCanonical[tmp, UseMetricOnVBundle->{tan}];
	];

	If[verbose, xSVTUtilities`PrintLevel["Sorting covariant derivatives.", 1]];
	tmp = tmp // SortCovDs;
	tmp = SeparateMetric[metric][tmp];
	
	If[verbose, xSVTUtilities`PrintLevel["Converting covariant derivatives into partial derivatives.", 1]];
	tmp = ChangeCovD[tmp, cd, PD];

	If[tometric,
		If[verbose, xSVTUtilities`PrintLevel["Replacing Riemann tensors with Christoffel symbols.", 1]];
		tmp = tmp // RiemannToChristoffel;
		tmp = Expand[#]&/@tmp;
		If[verbose, xSVTUtilities`PrintLevel["Replacing Christoffel symbols with metric derivatives.", 1]];
		tmp = tmp // ChristoffelToGradMetric;
	];

	If[verbose, xSVTUtilities`PrintLevel["Canonicalizing expression.", 1]];
	tmp = tmp // NoScalar;
	tmp = Expand[#]&/@tmp;
	tmp = xSVTUtilities`ListifyExpr[tmp, "Part", 1, {}];
	If[dotocanonical,
		tmp = ToCanonical[#, UseMetricOnVBundle -> None]&/@tmp;
	];
	tmp = xSVTUtilities`DeListifyExpr[tmp];
	If[dotocanonical,
		tmp = ToCanonical[tmp, UseMetricOnVBundle -> None];
	];
	If[verbose, xSVTUtilities`PrintLevel["Finished GRToBuildingBlocks.", 0]];

	tmp
]


(* ::Subsection::Closed:: *)
(*Conformal Transformations*)


ConformalTransformation[expr_] := Module[{tmp},
	tmp = expr;
	tmp = WeylToRiemann@tmp;
	tmp = RiemannDownToRiemann@tmp;
	tmp = SeparateMetric[metricg][tmp];
	tmp = ChangeCurvature[tmp, CD, CDtilde];
	tmp = ChangeCovD[tmp, CD, CDtilde];
	tmp = ChristoffelToGradConformal[tmp, metricg, metricgtilde];
	tmp = RiemannToWeyl@tmp;
	tmp = tmp /.ConformalRules[metricg, metricgtilde];
	tmp = ContractMetric@tmp;
	tmp = NoScalar@tmp;
	tmp = SeparateMetric[metricgtilde][tmp];
	tmp = ToCanonical[tmp, UseMetricOnVBundle -> None];
	tmp
]


InverseConformalTransformation[expr_] := Module[{tmp},
	tmp = expr;
	tmp = WeylToRiemann@tmp;
	tmp = RiemannDownToRiemann@tmp;
	tmp = SeparateMetric[metricgtilde][tmp];
	tmp = ChangeCurvature[tmp, CDtilde, CD];
	tmp = ChangeCovD[tmp, CDtilde, CD];
	tmp = ChristoffelToGradConformal[tmp, metricgtilde, metricg];
	tmp = RiemannToWeyl@tmp;
	tmp = tmp /.ConformalRules[metricgtilde, metricg];
	tmp = ContractMetric@tmp;
	tmp = Simplification@tmp;
	tmp = NoScalar@tmp;
	tmp = SeparateMetric[metricg][tmp];
	tmp = ToCanonical@tmp;
	tmp
]


(* ::Section:: *)
(*3+1 Decomposition*)


(* ::Subsection::Closed:: *)
(*SplitAndExpand*)


Options[SplitAndExpand] = {
	UseDerivedResults   -> True,
	CheckDivTraceFree -> True,
	FullExpand -> True,
	DecompositionRules  -> "$SVTDecompositionRules",
	Nsplits   -> "All"
};

SplitAndExpand[expr_, freeindsrules_, opts : OptionsPattern[{SplitAndExpand, GlobalOptionsSVT}]] := Module[
	{
	(** Read options **)
	verbose = OptionValue@Verbose,
	checkdivtracefree = OptionValue@CheckDivTraceFree,
	fullexpand = OptionValue@FullExpand,
	tanm1 = Tangent@OptionValue@Manifold1D,
	tanm3 = Tangent@OptionValue@Manifold3D,
	tanm4 = Tangent@OptionValue@Manifold4D,
	metric3 = OptionValue@Metric3D,
	metric4 = OptionValue@Metric4D,
	nsplits = OptionValue@Nsplits,
	usederived = OptionValue@UseDerivedResults,
	baserules = ToExpression[OptionValue@DecompositionRules][[1]],
	derivedrules = Flatten@ToExpression[OptionValue@DecompositionRules][[2]],
	(** Additional variables **)
	timevecs, tmpexpr, listall, subs, mod, count
	},

	(** Check that the input is as expected **)
	On[Assert];
	Assert[Head[freeindsrules]==List && Apply[And, Or[Head[#]===Rule,Head[#]===RuleDelayed]&/@freeindsrules]];
	Assert[BooleanQ@verbose];
	Assert[BooleanQ@checkdivtracefree];
	Assert[BooleanQ@fullexpand];
	Assert[VBundleQ@tanm1 && DimOfVBundle@tanm1==1];
	Assert[VBundleQ@tanm3 && DimOfVBundle@tanm3==3];
	Assert[VBundleQ@tanm4 && DimOfVBundle@tanm4==4];
	Assert[MetricQ@metric4 && VBundleOfMetric@metric4==tanm4];
	Assert[BooleanQ@usederived];
	Assert[Head[baserules]==List && Apply[And, Or[Head[#]===Rule,Head[#]===RuleDelayed]&/@baserules]];
	Assert[Head[derivedrules]==List && Apply[And, Or[Head[#]===Rule,Head[#]===RuleDelayed]&/@derivedrules]];
	Off[Assert];

	If[verbose, xSVTUtilities`PrintLevel["Started SplitAndExpand.", 0]];
	tmpexpr = expr;
	
	(* Indices to split *)
	listall = IndicesOf[tanm4, Dummy, Up][tmpexpr];
	If[And[IntegerQ@nsplits, nsplits<Length[listall]],
		mod = Take[listall, -Mod[Length[listall], nsplits]];
		listall = Partition[listall, nsplits];
		If[Length[mod]>0, listall = Append[listall, mod];];,
		listall = {listall};
	];
	
	If[verbose, xSVTUtilities`PrintLevel["Expanding dummy indices.", 1]];
	For[count=1, count<=Length[listall], count++,
		subs = Table[listall[[count]][[col]] -> IndexList[DummyIn[tanm3], DummyIn[tanm1]], {col, Length[listall[[count]]]}];
		tmpexpr = TraceDummy[tmpexpr, subs];
		tmpexpr = tmpexpr //.Flatten[baserules] // Expand;
		If[usederived,
			tmpexpr = tmpexpr //.Flatten[derivedrules] // Expand // NoScalar;
		];
	];

	If[verbose, xSVTUtilities`PrintLevel["Replacing free indices.", 1]];
	If[Not[freeindsrules===None],
		tmpexpr = tmpexpr //.freeindsrules;
	];
	timevecs = IndicesOf[Free, tanm1][tmpexpr] /.IndexList->List;
	timevecs = Cases[timevecs,a_:>timevec[-a]];
	timevecs = timevecs /.List->Times;
	tmpexpr = tmpexpr timevecs // Expand;
	tmpexpr = tmpexpr //.Flatten[baserules] // Expand;
	If[usederived,
		tmpexpr = tmpexpr //.Flatten[derivedrules] // Expand // NoScalar;
	];

	If[verbose, xSVTUtilities`PrintLevel["Removing traces and divergences of vectors and tensors.", 1]];
	If[checkdivtracefree,
		tmpexpr = tmpexpr // xSVTUtilities`DivTraceFree;
	];
	If[fullexpand,
		tmpexpr = tmpexpr // ReplaceDummies;
		tmpexpr = ToCanonical[tmpexpr, UseMetricOnVBundle->{metric3}];
	];
	If[verbose, xSVTUtilities`PrintLevel["Finished SplitAndExpand.", 0]];
	tmpexpr // NoScalar

]


(* ::Subsection::Closed:: *)
(*SplitSpaceTime*)


SplitSpaceTime[expr_, freeindsrules_, opts : OptionsPattern[{SplitSpaceTime, GlobalOptionsSVT}]] := Module[
	{
	(** Read options **)
	verbose = OptionValue@Verbose,
	tanm1 = Tangent@OptionValue@Manifold1D,
	tanm3 = Tangent@OptionValue@Manifold3D,
	tanm4 = Tangent@OptionValue@Manifold4D,
	metric4 = OptionValue@Metric4D,
	(** Additional variables **)
	timevecs, tmpexpr, listall, subs
	},

	(** Check that the input is as expected **)
	On[Assert];
	Assert[Head[freeindsrules]==List && Apply[And, Or[Head[#]===Rule,Head[#]===RuleDelayed]&/@freeindsrules]];
	Assert[BooleanQ@verbose];
	Assert[VBundleQ@tanm1 && DimOfVBundle@tanm1==1];
	Assert[VBundleQ@tanm3 && DimOfVBundle@tanm3==3];
	Assert[VBundleQ@tanm4 && DimOfVBundle@tanm4==4];
	Assert[MetricQ@metric4 && VBundleOfMetric@metric4==tanm4];
	Off[Assert];

	If[verbose, xSVTUtilities`PrintLevel["Started SplitSpaceTime.", 0]];
	If[verbose, xSVTUtilities`PrintLevel["Splitting dummy indices.", 1]];
	tmpexpr = expr // SeparateMetric[metric4];
	listall = IndicesOf[tanm4, Dummy, Up][tmpexpr];
	subs = Table[listall[[col]] -> IndexList[DummyIn[tanm3], DummyIn[tanm1]], {col, Length[listall]}];
	tmpexpr = TraceDummy[tmpexpr, subs];
	
	If[verbose, xSVTUtilities`PrintLevel["Replacing free indices.", 1]];
	If[Not[freeindsrules===None],
		tmpexpr = tmpexpr //.freeindsrules;
	];
	timevecs = IndicesOf[Free, tanm1][tmpexpr] /.IndexList->List;
	timevecs = Cases[timevecs,a_:>timevec[-a]];
	timevecs = timevecs /.List->Times;
	tmpexpr = tmpexpr timevecs // Expand;

	If[verbose, xSVTUtilities`PrintLevel["Finished SplitSpaceTime.", 0]];
	tmpexpr
]


(* ::Subsection::Closed:: *)
(*SVTPerturbation*)


SVTPerturbation[expr_, order_, opts : OptionsPattern[{SVTPerturbation, GlobalOptionsSVT}]] := Module[
	{
	(** Read options **)
	verbose = OptionValue@Verbose,
	(** Additional variables **)
	tmpexpr
	},
	
	(** Check that the input is as expected **)
	On[Assert];
	Assert[BooleanQ@verbose];
	Assert[IntegerQ@order && order>=0];
	Off[Assert];

	If[verbose, xSVTUtilities`PrintLevel["Started SVTPerturbation.", 0]];
	tmpexpr = Perturbation[expr, order];
	tmpexpr = tmpexpr // ExpandPerturbation;
	tmpexpr = ToCanonical[tmpexpr, UseMetricOnVBundle->None];
	If[verbose, xSVTUtilities`PrintLevel["Finished SVTPerturbation.", 0]];
	tmpexpr
]


(* ::Subsection::Closed:: *)
(*SVTExpand*)


Options[SVTExpand] = {
	UseDerivedResults   -> True,
	CheckDivTraceFree -> True,
	FullExpand -> True,
	DecompositionRules  -> "$SVTDecompositionRules"
};

SVTExpand[expr_, opts:OptionsPattern[{SVTExpand, GlobalOptionsSVT}]] := Module[
	{
	(** Read options **)
	verbose = OptionValue@Verbose,
	metric3 = OptionValue@Metric3D,
	usederived = OptionValue@UseDerivedResults,
	baserules = ToExpression[OptionValue@DecompositionRules][[1]],
	derivedrules = Flatten@ToExpression[OptionValue@DecompositionRules][[2]],
	checkdivtracefree = OptionValue@CheckDivTraceFree,
	fullexpand = OptionValue@FullExpand,
	tanm3 = Tangent@OptionValue@Manifold3D,
	(** Additional variables **)
	tmpexpr, time1, time2
	},

	(** Check that the input is as expected **)
	On[Assert];
	Assert[BooleanQ@verbose];
	Assert[BooleanQ@usederived];
	Assert[BooleanQ@checkdivtracefree];
	Assert[BooleanQ@fullexpand];
	Assert[Head[baserules]==List && Apply[And, Or[Head[#]===Rule,Head[#]===RuleDelayed]&/@baserules]];
	Assert[Head[derivedrules]==List && Apply[And, Or[Head[#]===Rule,Head[#]===RuleDelayed]&/@derivedrules]];
	Off[Assert];
	
	tmpexpr = expr //.Flatten[baserules] // Expand;
	If[Not@FlatMetricQ@metric3,
		tmpexpr = GradMetricToChristoffel[tmpexpr, metric3, PD];
		tmpexpr = GradMetricToChristoffel[tmpexpr, metric3, PD] // Expand;
		tmpexpr = ChangeCovD[tmpexpr, PD, CovDOfMetric@metric3];
		tmpexpr = Expand[tmpexpr];
		tmpexpr = SeparateMetric[metric3][tmpexpr];	
		tmpexpr = SortCovDs[tmpexpr, CovDOfMetric@metric3];	
		tmpexpr = tmpexpr /.SymmetricSpaceRules[CovDOfMetric@metric3, kappa];
	];
	If[usederived,
		tmpexpr = tmpexpr //. Dispatch[derivedrules];
	];

	If[checkdivtracefree,
		tmpexpr = tmpexpr // Expand;
		tmpexpr = tmpexpr // xSVTUtilities`DivTraceFree;
	];
	If[fullexpand,
		tmpexpr = tmpexpr // NoScalar // ReplaceDummies;
		tmpexpr = ToCanonical[tmpexpr, UseMetricOnVBundle->{metric3}];
	];
	tmpexpr // NoScalar
	
	(*
	tmpexpr = tmpexpr // Expand // ContractMetric;
	tmpexpr = tmpexpr // xSVTUtilities`FirstS;
	tmpexpr = tmpexpr // xSVTUtilities`DivFree;
	(*tmpexpr = tmpexpr // xSVTUtilities`FirstDummies // NoScalar;*)
	tmpexpr = ToCanonical[tmpexpr, UseMetricOnVBundle->{metric3}];
	tmpexpr = NoScalar@tmpexpr // xSVTUtilities`mySeparateMetric[{PD,CD}, tanm3] // Expand;
	(*tmpexpr = tmpexpr // SeparateMetric[metric3] // Expand;*)
	tmpexpr = tmpexpr // xSVTUtilities`FirstT;
	tmpexpr = ToCanonical[tmpexpr, UseMetricOnVBundle->{metric3}];
	tmpexpr = tmpexpr // ReplaceDummies;
	tmpexpr // NoScalar*)
]


(* ::Subsection::Closed:: *)
(*SVTDecomposition*)


Options[SVTDecomposition] = Join[{
	SVTPerturbationQ           -> True,
	GRToBuildingBlocksQ        -> True,
	SplitSpaceTimeQ            -> True,
	SVTExpandQ                 -> True,
	StoreResultQ               -> False,
	StorePosition              -> 1,
	StoreName                  -> None,
	MaxBytesPrint              -> 20000
}, Options[GRToBuildingBlocks], Options[SplitSpaceTime], Options[SVTPerturbation], Options[SVTExpand], Options[Listify]];

SVTDecomposition[expr_, orderPT_, freeindsrules_, opts : OptionsPattern[{SVTDecomposition, GlobalOptionsSVT}]] := Module[
	{
	(** Read options **)
	verbose                 = OptionValue@Verbose,
	runSVTPerturbation      = OptionValue@SVTPerturbationQ,
	runGRToBuildingBlocks   = OptionValue@GRToBuildingBlocksQ,
	runSplitSpaceTime       = OptionValue@SplitSpaceTimeQ,
	runSVTExpand            = OptionValue@SVTExpandQ,
	cd                      = CovDOfMetric@OptionValue@Metric4D,
	storeresults            = OptionValue@StoreResultQ,
	tanm1                   = Tangent@OptionValue@Manifold1D,
	tanm3                   = Tangent@OptionValue@Manifold3D,
	tanm4                   = Tangent@OptionValue@Manifold4D,
	decrules                = OptionValue@DecompositionRules,
	storeposition           = OptionValue@StorePosition,
	storename               = OptionValue@StoreName,
	bytesprint              = OptionValue@MaxBytesPrint,
	baserules               = ToExpression[OptionValue@DecompositionRules][[1]],
	(** Additional variables **)
	tmpexpr = expr,
	time1, time2, opts1, opts2, opts3
	},

	(** Check that the input is as expected **)
	On[Assert];
	Validate[tmpexpr];
	Assert[IntegerQ@orderPT && orderPT>=0];
	Assert[BooleanQ@verbose];
	Assert[BooleanQ@runSVTPerturbation];
	Assert[BooleanQ@runGRToBuildingBlocks];
	Assert[BooleanQ@runSplitSpaceTime];
	Assert[BooleanQ@runSVTExpand];
	Assert[BooleanQ@storeresults];
	Assert[VBundleQ@tanm1 && DimOfVBundle@tanm1==1];
	Assert[VBundleQ@tanm3 && DimOfVBundle@tanm3==3];
	Assert[VBundleQ@tanm4 && DimOfVBundle@tanm4==4];
	Assert[IntegerQ@bytesprint];

	If[runSVTPerturbation, Assert[IntegerQ[orderPT] && orderPT>=0]];
	If[runSplitSpaceTime,
		Assert[Head[freeindsrules]==List];
		Assert[AllTrue[freeindsrules, Head[#]===Rule || Head[#]===RuleDelayed &]];
		With[{
			indsL = Sort[#[[1]]&/@freeindsrules //.List->IndexList],
			indsR = Sort[#[[2]]&/@freeindsrules //.List->IndexList]
			},
			Assert[AllTrue[indsL, VBundleOfIndex[#]===tanm4 && UpIndexQ[#] &]];
			Assert[AllTrue[indsR, (VBundleOfIndex[#]===tanm3 || VBundleOfIndex[#]===tanm1) && UpIndexQ[#] &]];
			Assert[Length[indsL]==Length[DeleteDuplicates[indsL]]];
			Assert[Length[indsR]==Length[DeleteDuplicates[indsR]]];
			Assert[Evaluate[Sort[Abs[#]&/@IndicesOf[Free][tmpexpr] //.Abs[a_]:>a]]===indsL];
		];
	];
	If[storeresults, Assert[xTensorQ@Head@storename]];
	Assert[Head[OptionValue@ListMethod]===List || Head[OptionValue@ListMethod]===String];
	If[Head[OptionValue@ListMethod]===List, Assert[Length[OptionValue@ListMethod]==4]];
	Off[Assert];
	
	opts2 = xSVTUtilities`FindOptions[{opts}, SVTDecomposition, Listify];

	(* Substitute the stress energy tensor with its definition *)
	tmpexpr = tmpexpr //.$StressEnergyDecomposition // Expand;

	(* Perturbation *)
	If[runSVTPerturbation && orderPT>0,
		If[verbose, xSVTUtilities`PrintLevel["1 - Running SVTPerturbation module", 0]];
		time1 = SessionTime[];
		opts1 = xSVTUtilities`FindOptions[{opts}, SVTDecomposition, SVTPerturbation];
		opts3 = opts2 /.Rule[ListMethod,val_]/;Head[val]===List:>Rule[ListMethod,val[[1]]];
		tmpexpr = Listify[SVTPerturbation, tmpexpr, {orderPT, opts1}, opts3];
		time2 = SessionTime[];
		If[verbose, xSVTUtilities`PrintLevel["Done! Evaluated module in "<>ToString[time2-time1]<>" seconds.", 1]];,
		If[verbose, xSVTUtilities`PrintLevel["1 - No SVTPerturbation module requested. I am skipping it!", 0]];
	];

	(* GRToBuildingBlocks *)
	If[runGRToBuildingBlocks,
		If[verbose, xSVTUtilities`PrintLevel["2 - Running GRToBuildingBlocks module", 0]];
		time1 = SessionTime[];
		opts1 = xSVTUtilities`FindOptions[{opts}, SVTDecomposition, GRToBuildingBlocks];
		opts3 = opts2 /.Rule[ListMethod,val_]/;Head[val]===List:>Rule[ListMethod,val[[2]]];
		tmpexpr = Listify[GRToBuildingBlocks, tmpexpr, {cd, opts1}, opts3];
		time2 = SessionTime[];
		If[verbose, xSVTUtilities`PrintLevel["Done! Evaluated module in "<>ToString[time2-time1]<>" seconds.", 1]];,
		If[verbose, xSVTUtilities`PrintLevel["2 - No GRToBuildingBlocks module requested. I am skipping it!", 0]];
	];

	(* SplitSpaceTime *)
	If[runSplitSpaceTime,
		If[verbose, xSVTUtilities`PrintLevel["3 - Running SplitSpaceTime module", 0]];
		time1 = SessionTime[];
		opts1 = xSVTUtilities`FindOptions[{opts}, SVTDecomposition, SplitSpaceTime];
		opts3 = opts2 /.Rule[ListMethod,val_]/;Head[val]===List:>Rule[ListMethod,val[[3]]];
		tmpexpr = Listify[SplitSpaceTime, tmpexpr, {freeindsrules, opts1}, opts3];
		time2 = SessionTime[];
		If[verbose, xSVTUtilities`PrintLevel["Done! Evaluated module in "<>ToString[time2-time1]<>" seconds.", 1]];,
		If[verbose, xSVTUtilities`PrintLevel["3 - No SplitSpaceTime module requested. I am skipping it!", 0]];
	];

	(* SVTExpand *)
	If[runSVTExpand,
		If[verbose, xSVTUtilities`PrintLevel["4 - Running SVTExpand module", 0]];
		time1 = SessionTime[];
		opts1 = xSVTUtilities`FindOptions[{opts}, SVTDecomposition, SVTExpand];
		opts3 = opts2 /.Rule[ListMethod,val_]/;Head[val]===List:>Rule[ListMethod,val[[4]]];
		tmpexpr = Listify[SVTExpand, tmpexpr, {opts1}, opts3];
		time2 = SessionTime[];
		If[verbose, xSVTUtilities`PrintLevel["Done! Evaluated module in "<>ToString[time2-time1]<>" seconds.", 1]];,
		If[verbose, xSVTUtilities`PrintLevel["4 - No SVTExpand module requested. I am skipping it!", 0]];
	];

	(* storeresults *)
	If[storeresults,
		If[verbose, xSVTUtilities`PrintLevel["5 - Storing result in $DecompositionRules", 0]];
		Module[{
			timevecs, right, rule, step, myUnion
		},
			timevecs = IndicesOf[Free,tanm1][storename] /.IndexList->List;
			timevecs = Cases[timevecs,a_:>timevec[a]];
			timevecs = timevecs /.List->Times;
			right = timevecs*tmpexpr // Expand // ReplaceDummies // ScreenDollarIndices;
			rule = MakeRule[{Evaluate@storename, Evaluate@right}, Evaluate->True];
			If[verbose,
				If[ByteCount[right]<=bytesprint,
					xSVTUtilities`PrintLevel[Row[{ScreenDollarIndices@storename, " \[RuleDelayed] ", ScreenDollarIndices@right}], 1];,
					xSVTUtilities`PrintLevel[Row[{ScreenDollarIndices@storename, " \[RuleDelayed] ... (too long expression!)"}], 1];
				];
			];
            Function[{lhs}, lhs = Insert[Symbol[decrules], rule[[1]], {2,storeposition,-1}], HoldAll] @@ MakeExpression[decrules, StandardForm];
		];
	];

	tmpexpr
]


(* ::Section:: *)
(*PrintWell*)


(* ::Subsection::Closed:: *)
(*PrintWell*)


xTensorFormStop[InertHead]
SetAttributes[interpretbox, HoldFirst];
interpretbox[expr_, box_] := InterpretationBox[StyleBox[box, AutoSpacing -> False, ShowAutoStyles -> False], expr, Editable -> False];
xTensorFormStart[InertHead] := MakeBoxes[ih_Symbol?InertHeadQ[expr_, z___], StandardForm] := interpretbox[ih[expr, z], RowBox[{PrintAs[Unevaluated[ih]], "", MakeBoxes[expr, StandardForm], ""}]];
xTensorFormStop[InertHead] := MakeBoxes[ih_Symbol?InertHeadQ[expr_, z___], StandardForm] =.;
xTensorFormStart[InertHead]
DefInertHead[Lap, ContractThrough -> {delta, g}, PrintAs -> "\!\(\*SuperscriptBox[\(\[Del]\), \(2\)]\)"]
LinearQ[Lap] ^= True;
Lap[PD[i_?TangentM3`pmQ]@expr_] := PD[i]@Lap@expr
Lap[expr1_ + expr2_] := Lap[expr1] + Lap[expr2]
Lap[expr1_ * expr2_] /; !StringMatchQ[ToString[expr1], "*pert*"] := expr1 * Lap[expr2]


DefInertHead[invLap, ContractThrough -> {delta, g}, PrintAs -> "\!\(\*SuperscriptBox[\(\[Del]\), \(-2\)]\)"]
invLap[expr1_ + expr2_] := invLap[expr1] + invLap[expr2]
invLap[expr1_ * expr2_] /; !StringMatchQ[ToString[expr1], "*pert*"] := expr1 * invLap[expr2]


invLap[Lap[expr_]] := expr
Lap[invLap[expr_]] := expr
(*invLap[expr1_*Lap[expr2_]] := expr1*expr2/2-invLap[PD[-i]@expr1 PD[i]@expr2]
invLap[PD[-i_?TangentM3`Q]@expr1_*PD[i_?TangentM3`Q]@expr2_] := expr1*expr2/2-invLap[Lap[expr1] expr2]/2-invLap[Lap[expr2] expr1]/2*)


ToLaplacian[bigexpr_] := If[ToString[bigexpr] == ToString[0] || Length[IndicesOf[PD][bigexpr]]<2, 
      bigexpr, If[Length[IndicesOf[TangentM3, PD, Dummy][bigexpr]] > 0, 
        Nest[Lap, Level[bigexpr //.PD[i_?TangentM3`pmQ]@PD[j_?TangentM3`pmQ]@expr_ /; (MemberQ[IndicesOf[TangentM3, Dummy][bigexpr], j] && 
        MemberQ[IndicesOf[TangentM3, Free][bigexpr], i]) :> PD[j]@PD[i]@expr, Length[IndicesOf[TangentM3, Dummy][bigexpr]]][[1]], 
        Length[IndicesOf[TangentM3, Dummy][bigexpr]]/2], bigexpr]]
ToLaplacian[Times[x_, y_]] := Times[ToLaplacian[x], ToLaplacian[y]]
ToLaplacian[x_ + y_] := ToLaplacian[x] + ToLaplacian[y]


PrintWell[expr_] := Module[{tmp},
	tmp = xSVTUtilities`FirstT@expr;
	tmp = tmp //.PD[-a_?TangentM1`Q]@tens_?xTensorQ[inds___] /; !StringMatchQ[ToString[tens],"*prime*"]:> timevec[-a] ToExpression["prime" <> ToString[tens]][inds];
	tmp = tmp //.PD[-a_?TangentM1`Q]@tens_?xTensorQ[inds___] /; StringMatchQ[ToString[tens],"*prime*"]:> timevec[-a] ToExpression["p" <> ToString[tens]][inds];
	tmp = tmp // ContractMetric // ToLaplacian // NoScalar
]


(* ::Subsection::Closed:: *)
(*UnPrintWell*)


UnPrintWell[expr_]:= Module[{tmp}, tmp = expr;
	tmp = tmp //.Lap[tens_]:>Module[{i=DummyIn[TangentM3]},PD[-i]@PD[i]@tens] // ToCanonical // ReplaceDummies;
	tmp = tmp //.tens_[LI[order_],inds___]^n_/; StringMatchQ[ToString[tens],"pp*ime*"] :>PutScalar[Module[{a=DummyIn[TangentM1]}, PutScalar[timevec[a] PD[-a]@ToExpression[StringDrop[ToString[tens],1]][LI[order],inds]]^n]];
	tmp = tmp //.tens_[LI[order_],inds___]/; StringMatchQ[ToString[tens],"pp*ime*"] :>PutScalar[Module[{a=DummyIn[TangentM1]}, timevec[a] PD[-a]@ToExpression[StringDrop[ToString[tens],1]][LI[order],inds]]];
	tmp = tmp //.tens_[LI[order_],inds___]^n_/; StringMatchQ[ToString[tens],"prime*"] :>PutScalar[Module[{a=DummyIn[TangentM1]}, Scalar[timevec[a] PD[-a]@ToExpression[StringDrop[ToString[tens],5]][LI[order],inds]]^n]];
	tmp = tmp //.tens_[LI[order_],inds___]/; StringMatchQ[ToString[tens],"prime*"] :>PutScalar[Module[{a=DummyIn[TangentM1]}, timevec[a] PD[-a]@ToExpression[StringDrop[ToString[tens],5]][LI[order],inds]]];
	tmp = tmp // SeparateMetric[] // NoScalar
]


(* ::Subsection::Closed:: *)
(*CollectPerts*)


CollectPerts[expr_, options___] := CollectPerts[expr, {}, options]
CollectPerts[expr_, {more___}, options___] := Module[{FindPerts, expr1, expr2, tmp, tens, order},
	tmp = expr // PrintWell // ReplaceDummies;
	FindPerts[expr1_ + expr2_] := FindPerts[expr1] + FindPerts[expr2];
	FindPerts[expr1_ * expr2_] /; !StringMatchQ[ToString[expr1], "*pert*"] := FindPerts[expr2];
	tens = FindPerts[tmp] //.Plus->List;
	tens = tens //.n_ FindPerts[expr1_] :> FindPerts[expr1];
	tens = tens //.FindPerts[expr1_] :> expr1;
	(* Order perturbations *)
	order = List[#]&/@tens;
	order = ReplaceRepeated[order,Times->List];
	order = Flatten[#]&/@order;
	order = Replace[order,pert_^n_:>n,{2}];
	order = Replace[order,pert_/;Not@IntegerQ[pert]:>1,{2}];
	order = ReplaceRepeated[#,List->Plus]&/@order;
	order = Ordering@order;
	tens = Reverse@tens[[order]];
	Collect[tmp, Join[tens, {more}], options]
]


(* ::Subsection::Closed:: *)
(*HighlightSVT*)


HighlightSVT[terms_][expr_]:=HighlightSVT[expr, terms, None]
(*HighlightSVT[terms_, colors_][expr_]:=HighlightSVT[expr, terms, colors]*)
HighlightSVT[expr_, terms_]:=HighlightSVT[expr, terms, None]
HighlightSVT[expr_, terms_, colors_]:=Module[{tmp, cols, count},
	tmp=expr;

	If[Not@ListQ@colors,
		cols = Table[colors, {i, Length@terms}];,
		cols = colors;
	];

	For[count=1, count<=Length@terms, count++,
		If[cols[[count]]===None,
			tmp=tmp /.terms[[count]]:>Highlighted[terms[[count]]];,
			tmp=tmp /.terms[[count]]:>Highlighted[terms[[count]], Background->cols[[count]]];
		];
	];
	tmp
]


(* ::Section:: *)
(*Useful functions*)


(* ::Subsection::Closed:: *)
(*TimeDer*)


TimeDer[Equal[expr1_,expr2_]] := Equal[TimeDer[expr1], TimeDer[expr2]]
TimeDer[expr_, OptionsPattern[{GlobalOptionsSVT}]] := Module[
	{
	ind = DummyIn@Tangent@OptionValue@Manifold1D,
	tmp
	},
	tmp = timevec[ind] PD[-ind]@expr;
	tmp = tmp // Expand;
	ToCanonical[tmp, UseMetricOnVBundle -> None]
]


(* ::Subsection::Closed:: *)
(*FourierT*)


FourierT[expr1_ + expr2_] := FourierT[expr1] + FourierT[expr2]
FourierT[expr_?xSVTUtilities`HasPlusQ] := FourierT[Expand[expr]];
FourierT[expr_] := Module[{tmp, ispert, back, pert},
	tmp = Flatten[{expr} //.Times->List];
	ispert = Boole[xSVTUtilities`PertQ[# //.PD[__]@tens_:>tens]&/@tmp];
	back = Extract[tmp,Position[ispert,0]] //.List->Times;
	pert = Extract[tmp,Position[ispert,1]] //.List->Times;
	If[Total[ispert]==0,pert=1;];
	If[Total[ispert]==1,pert=xSVTUtilities`FourierTAtom[pert,kvec]];
	If[Total[ispert]==2,
		pert=1/2 (xSVTUtilities`FourierTAtom[pert[[1]],kvec1] xSVTUtilities`FourierTAtom[pert[[2]],kvec2]+xSVTUtilities`FourierTAtom[pert[[1]],kvec2] xSVTUtilities`FourierTAtom[pert[[2]],kvec1])
	];
	If[Total[ispert]>2,Print["Fourier transform, as it has been implemented here, can deal with at most the convolution of 2 functions"]; Return[]];
	back*pert // Expand
]


(* ::Subsection::Closed:: *)
(*Coeff*)


Coeff[Times[expr1_, expr2_]] /;xSVTUtilities`PertQ[expr2] := Coeff[expr1]*expr2
Coeff[Power[expr1_, n_]] /;xSVTUtilities`PertQ[expr1] := Coeff[1]*expr1^n
Coeff[Times[expr1_, Power[expr2_,n_]]] /;xSVTUtilities`PertQ[expr2] := Coeff[expr1]*expr2^n
Coeff[expr1_ + expr2_] := Coeff[expr1] + Coeff[expr2]
Coeff[expr_] /;xSVTUtilities`PertQ[expr] := Coeff[1] expr


(* ::Subsection::Closed:: *)
(*NDers*)


NDers[n_,type_:All][expr_] := Module[{tmp,order},
	tmp = expr // Expand;
	tmp = Replace[tmp,Plus->List,{1},Heads->True];
	If[ToString[Head[tmp]]!="List",tmp = {tmp}];
	If[type===All,
		order = Length[IndicesOf[PD][#]]&/@tmp;,
		order = Length[IndicesOf[PD,type][#]]&/@tmp
	];
	order = Boole[#==n]&/@order;
	tmp = tmp*order //.List->Plus;
	tmp
]


(* ::Subsection::Closed:: *)
(*ToPhysical & ToConformal (TODO)*)


ToPhysical[expr_] := Module[{hubblerules, primerules, match, sub, isolate, tmp},
	isolate[tmp1_+tmp2_] := isolate[tmp1] + isolate[tmp2];
	isolate[tmp1_*tmp2_] := isolate[tmp1] * isolate[tmp2];
	match[tens_, str_] := StringMatchQ[ToString[tens], str];
	sub[tens_, str1_, str2_] := ToExpression[StringReplace[ToString[tens], str1 -> str2]];
	hubblerules = {hubbleC[] :> scale[] hubbleP[],
		primehubbleC[] :> scale[]^2 (hubbleP[]^2 + dothubbleP[]), 
		pprimehubbleC[] :> scale[]^3 (ddothubbleP[] + 4 hubbleP[] dothubbleP[] + 2 hubbleP[]^3),
		ppprimehubbleC[] :> scale[]^4 (dddothubbleP[] + 4 dothubbleP[]^2 + 7 ddothubbleP[] hubbleP[] + 18 hubbleP[]^2 dothubbleP[] + 6 hubbleP[]^4)};
	primerules = {tens_ /; match[tens, "prime*"] :> scale[] sub[tens, "prime", "dot"],
		tens_ /; match[tens, "pprime*"] :> scale[]^2 (sub[tens, "pprime", "ddot"] + hubbleP[] sub[tens, "pprime", "dot"]),
		tens_ /; match[tens, "ppprime*"] :> scale[]^3 (sub[tens, "ppprime", "dddot"] + 3 hubbleP[] sub[tens, "ppprime", "ddot"]
			+ 2 hubbleP[]^2 sub[tens, "ppprime", "dot"] + dothubbleP[] sub[tens, "ppprime", "dot"]),
		tens_ /; match[tens, "pppprime*"] :> scale[]^4 (sub[tens, "pppprime", "ddddot"] + 6 hubbleP[] sub[tens, "pppprime", "dddot"]
		    + 11 hubbleP[]^2 sub[tens, "pppprime", "ddot"] + 4 dothubbleP[] sub[tens, "pppprime", "ddot"]
			+ 6 hubbleP[]^3 sub[tens, "pppprime", "dot"] + 7 hubbleP[] dothubbleP[] sub[tens, "pppprime", "dot"] + ddothubbleP[] sub[tens, "pppprime", "dot"])
			};
	tmp = isolate[PrintWell[expr]] //.hubblerules //.primerules // Expand;
	tmp //.isolate[tmp1_]:>tmp1 // Expand
]


(*ToConformal[expr_] := Module[{hubblerules, primerules, match, sub, isolate, tmp},
	isolate[tmp1_+tmp2_] := isolate[tmp1] + isolate[tmp2];
	isolate[tmp1_*tmp2_] := isolate[tmp1] * isolate[tmp2];
	match[tens_, str_] := StringMatchQ[ToString[tens], str];
	sub[tens_, str1_, str2_] := ToExpression[StringReplace[ToString[tens], str1 -> str2]];
	hubblerules = {hubbleP[] :> hubbleC[]/scale[],
		dothubbleP[] :> primehubbleC[]/scale[]^2 - hubbleP[]^2, 
		ddothubbleP[] :> pprimehubbleC[]/scale[]^3 - 4 hubbleP[] dothubbleP[] - 2 hubbleP[]^3,
		dddothubbleP[] :> ppprimehubbleC[]/scale[]^4 - 4 dothubbleP[]^2 - 7 ddothubbleP[] hubbleP[] - 18 hubbleP[]^2 dothubbleP[] - 6 hubbleP[]^4};
	primerules = {tens_ /; match[tens, "dot*"] :> sub[tens, "dot", "prime"]/scale[],
		tens_ /; match[tens, "ddot*"] :> sub[tens, "ddot", "pprime"]/scale[]^2 - hubbleC[]/scale[] sub[tens, "ddot", "dot"],
		tens_ /; match[tens, "dddot*"] :> sub[tens, "dddot", "ppprime"]/scale[]^3 - 3 hubbleC[]/scale[] sub[tens, "dddot", "ddot"]
			- 2 (hubbleC[]/scale[])^2 sub[tens, "dddot", "dot"] - (primehubbleC[]/scale[]^2 - hubbleC[]^2/scale[]^2) sub[tens, "dddot", "dot"]};
	tmp = isolate[PrintWell[expr]] //.hubblerules //.primerules // Expand;
	tmp //.isolate[tmp1_]:>tmp1 // Expand
]*)


(* ::Subsection::Closed:: *)
(*GaugeTransformation*)


GaugeTransformation[ten_, gen_, inds___] := Module[{FindPerts,tmpL,tmpR,ruleL},
	FindPerts[List[terms__]] := FindPerts[#]&/@List[terms];
	FindPerts[expr1_ + expr2_] := FindPerts[expr1] + FindPerts[expr2];
	FindPerts[expr1_ * expr2_] /; !StringMatchQ[ToString[expr1], "*pert*"] := FindPerts[expr2];
	FindPerts[tens_]/;xSVTUtilities`PertQ[tens] := tens;
	tmpR = GaugeChange[ten,gen] // LieDToCovD // Expand;
	tmpR = SplitSpaceTime[tmpR, inds];
	tmpR = SVTExpand[tmpR];
	tmpL = SplitSpaceTime[ten, inds];
	tmpL = SVTExpand[tmpL];
	ruleL = FindPerts[tmpL //.Plus->List];
	ruleL = {ruleL} // Flatten;
	ruleL = ruleL //.PD[_]@tens_:>tens //.tens_[LI[_],___]:>tens;
	ruleL = MapThread[Rule,{ruleL,ToExpression[ToString[#]<>"G"]&/@ruleL}];
	tmpL = tmpL //.ruleL;
	-tmpL+tmpR
]


(* ::Subsection::Closed:: *)
(*QuasiStatic*)


QuasiStatic[expr_] := QuasiStatic[expr, 0]
QuasiStatic[expr_, DeltaLeading_] := Module[
	{
	tmp,
	nTders, nSders, orderders,
	perts, pertsunique, pos, max,
	ismax,
	wT = 0,
	wS = 1/2
	},
	
	(* Listify sums in expr *)
	tmp = expr // Expand;
	tmp = Replace[tmp, Plus->List, {1}, Heads->True];
	If[ToString[Head[tmp]]!="List", tmp = {tmp}];

	(* Count number of derivatives and weight them *)
	nTders = Length[IndicesOf[PD,TangentM1][#]]&/@tmp;
	nSders = Length[IndicesOf[PD,TangentM3][#]]&/@tmp;
	orderders = wT*nTders+wS*nSders;

	(* Get perturbations for each term and delete duplicates *)
	perts = Coeff[#]&/@tmp //.Coeff[__]:>1 //.PD[_]@smth_:>smth;
	pertsunique = DeleteDuplicates@perts;

	(* Get maximum derivatives for each unique set of perturbations *)
	pos = Position[perts, #]&/@pertsunique;
	max = Extract[orderders, #]&/@pos;
	max = Max[#]&/@max;

	(* Create filter for max order *)
	ismax[pert_, val_] := val >= Evaluate[pert //.MapThread[Rule, {pertsunique, max}]] - DeltaLeading;
	tmp = tmp*Boole[MapThread[ismax, {perts, orderders}]];

	tmp //.List->Plus
]


(*QuasiStaticSoft[expr_] := QuasiStaticSoft[expr, 0]
QuasiStaticSoft[expr_, DeltaLeading_] := Module[
	{
	tmp,
	nTders, nSders, orderders,
	perts, pertsunique, pos, max,
	ismax,
	wT = 0,
	wS = 1/2
	},
	
	(* Listify sums in expr *)
	tmp = expr // Expand;
	tmp = Replace[tmp, Plus->List, {1}, Heads->True];
	If[ToString[Head[tmp]]!="List", tmp = {tmp}];

	(* Count number of derivatives and weight them *)
	nTders = Length[IndicesOf[PD,TangentM1][#]]&/@tmp;
	nSders = Length[IndicesOf[PD,TangentM3][#]]&/@tmp;
	orderders = wT*nTders+wS*nSders;

	(* Get perturbations for each term and delete duplicates *)
	perts = Coeff[#]&/@tmp //.Coeff[__]:>1 //.PD[_]@smth_:>smth;

	(* Fix relations between perturbations *)
	perts = perts //.pertpsi[LI[order_]]:>pertphi[LI[order]];
	perts = perts //.pertP[LI[order_]]:>pertphi[LI[order]];
	pertsunique = DeleteDuplicates@perts;

	(* Get maximum derivatives for each unique set of perturbations *)
	pos = Position[perts, #]&/@pertsunique;
	max = Extract[orderders, #]&/@pos;
	max = Max[#]&/@max;

	(* Create filter for max order *)
	ismax[pert_, val_] := val >= Evaluate[pert //.MapThread[Rule, {pertsunique, max}]] - DeltaLeading;
	tmp = tmp*Boole[MapThread[ismax, {perts, orderders}]];

	tmp //.List->Plus
]*)


QuasiStaticSoft[expr_] := QuasiStaticSoft[expr, 0]
QuasiStaticSoft[expr_, DeltaLeading_] := Module[
	{
	tmp,
	perts, order, orderperts, pertsunique, pos, max, ismax
	},
	
	orderperts[term_] := Module[{pertslist, nSders, count},
		
		(* Get number of derivatives and list of perturbations *)
		nSders = Length[IndicesOf[PD,TangentM3][term]];
		pertslist = term //.PD[i_]@smth_:>smth;

		(* Listify perturbations *)
		pertslist = Replace[pertslist, Times->List, {1}, Heads->True];
		pertslist = pertslist //.Power[pert_, n_]:>Table[pert, {i, n}];
		If[ToString[Head[pertslist]]!="List", pertslist = {pertslist}];
		pertslist = Flatten@pertslist;

		(* Apply hierarchy - pertpsi~pertP~pertphi*)
		pertslist = pertslist //.pertpsi[LI[ord_]]:>pertphi[LI[ord]];
		pertslist = pertslist //.pertP[LI[ord_]]:>pertphi[LI[ord]];
		(* Apply hierarchy - replace pertphi with pertdensity (order by order)*)
		count = Count[pertslist, pertphi[LI[1]]];
		pertslist = pertslist //.pertphi[LI[1]]:>pertdensity[LI[1]];
		nSders = nSders - 2*count;
		count = Count[pertslist, pertphi[LI[2]]];
		pertslist = pertslist //.pertphi[LI[2]]:>pertdensity[LI[2]];
		nSders = nSders - 2*count;
		count = Count[pertslist, pertphi[LI[3]]];
		pertslist = pertslist //.pertphi[LI[3]]:>pertdensity[LI[3]];
		nSders = nSders - 2*count;
		count = Count[pertslist, pertphi[LI[4]]];
		pertslist = pertslist //.pertphi[LI[4]]:>pertdensity[LI[4]];
		nSders = nSders - 2*count;
		(* Apply hierarchy - replace pertdensity[LI[n]] with pertdensity[LI[1]]^n *)
		pertslist = pertslist //.pertdensity[LI[ord_]]:>pertdensity[LI[1]]^ord;
		
		(* List to Times *)
		pertslist = pertslist //.List->Times;

		{pertslist, nSders}
	];
	
	(* Listify sums in expr *)
	tmp = expr // Expand;
	tmp = Replace[tmp, Plus->List, {1}, Heads->True];
	If[ToString[Head[tmp]]!="List", tmp = {tmp}];

	(* Get list of perturbations and num of derivatives for each term *)
	perts = Coeff[#]&/@tmp //.Coeff[__]:>1;
	order = orderperts[#]&/@perts;
	{perts, order} = MapThread[List, order];

	(* Get unique perturbations *)
	pertsunique = DeleteDuplicates@perts;

	(* Get maximum derivatives for each unique set of perturbations *)
	pos = Position[perts, #]&/@pertsunique;
	max = Extract[order, #]&/@pos;
	max = Max[#]&/@max;

	(* Create filter for max order *)
	ismax[pert_, val_] := val >= Evaluate[pert //.MapThread[Rule, {pertsunique, max}]] - DeltaLeading;
	tmp = tmp*Boole[MapThread[ismax, {perts, order}]];

	tmp //.List->Plus
]


(* ::Subsection:: *)
(*WeakField*)


Clear@WeakField
WeakField[expr_] := WeakField[expr, 0]
WeakField[expr_, DeltaLeading_] := Module[
	{
	wPhi         = 1,
	wPsi         = 1,
	wChi         = 1,
	wP           = 1,
	wSvec        = 2,
	whten        = 2,
	wDensity     = 0,
	wVelocity    = 1,
	wPressure    = 1,
	wShear       = 1,
	wVelocityVec = 2,
	wShearVec    = 2,
	wShearTen    = 2,
	wTders       = 0,
	wSders       = -1/2,
	tmp, perts, coeffs, order, OrderPerts, TimeDerivativeOrder, minorder, posorder
	},
	
	OrderPerts[term_] := Module[{nSders, nTders, pertslist, count},
		(* Get number of derivatives and list of perturbations *)
		nSders = Length[IndicesOf[PD,TangentM3][term]];
		nTders = Length[IndicesOf[PD,TangentM1][term]];
		pertslist = term //.PD[i_]@smth_:>smth;

		(* Listify perturbations *)
		pertslist = Replace[pertslist, Times->List, {1}, Heads->True];
		pertslist = pertslist //.Power[pert_, n_]:>Table[pert, {i, n}];
		If[ToString[Head[pertslist]]!="List", pertslist = {pertslist}];
		pertslist = Flatten@pertslist;

		(* Apply hierarchy - get perturbations order *)
		pertslist = pertslist //.pertphi[LI[ord_]] :> ord*wPhi;
		pertslist = pertslist //.pertpsi[LI[ord_]] :> ord*wPsi;
		pertslist = pertslist //.pertchi[LI[ord_]] :> ord*wChi;
		pertslist = pertslist //.pertP[LI[ord_]] :> ord*wP;
		pertslist = pertslist //.pertxi[LI[ord_]] :> ord*wP+wTders;
		pertslist = pertslist //.pertS[LI[ord_],i_] :> ord*wSvec;
		pertslist = pertslist //.perth[LI[ord_],i_,j_] :> ord*whten;
		pertslist = pertslist //.pertdensity[LI[ord_]] :> ord*wDensity;
		pertslist = pertslist //.pertvelocity[LI[ord_]] :> ord*wVelocity;
		pertslist = pertslist //.pertpressure[LI[ord_]] :> ord*wPressure;
		pertslist = pertslist //.pertshear[LI[ord_]] :> ord*wShear;
		pertslist = pertslist //.pertvelocityvec[LI[ord_],i_] :> ord*wVelocityVec;
		pertslist = pertslist //.pertshearvec[LI[ord_],i_] :> ord*wShearVec;
		pertslist = pertslist //.pertshearten[LI[ord_],i_,j_] :> ord*wShearTen;
		count = Total@pertslist;

		(* Apply hierarchy - add derivatives weights *)
		count += nSders*wSders;
		count += nTders*wTders;
		
		count
	];

	(* Number of Time derivatives in coefficients *)
	TimeDerivativeOrder[coeff_] := Module[{tmpint, q},
	
	  tmpint = coeff /. {
	    f_Symbol[] :> Module[{name, prefix, n},
	      name = SymbolName[f];
	      prefix = StringCases[name, RegularExpression["^p+rime"]];
	      n = Total[(StringLength[#] - 4) & /@ prefix] +
	          Boole[StringEndsQ[name, "hubbleC"]];
	      q^n
	    ]
	  };
	
	  Exponent[tmpint, q]
	];	

	(* Listify sums in expr *)
	tmp = expr // Expand;
	tmp = Replace[tmp, Plus->List, {1}, Heads->True];
	If[ToString[Head[tmp]]!="List", tmp = {tmp}];

	(* Get list of perturbations and coefficients *)
	perts = Coeff[#]&/@tmp;
	coeffs = Cases[perts, Coeff[x_] :> x, Infinity];
	perts = perts //.Coeff[__]:>1;
	(* Count number of time derivatives in coefficients *)
	coeffs = TimeDerivativeOrder /@ coeffs;
	(* Order of perturbations *)
	order = OrderPerts[#]&/@perts;
	(* Sum weights of perturbations and coefficients *)
	order += wTders*coeffs;
	
	(* Get minimum order *)
	minorder = Min@order;
	(* Create filter for max order *)
	posorder = Position[order, _?(# <= minorder + DeltaLeading &), {1}];
	
	(* Get final expression *)
	tmp = Extract[tmp, posorder];
	tmp = Total@tmp;
	
	tmp
]


(* ::Subsection::Closed:: *)
(*ApplyInvLap*)


ApplyInvLap[expr_] := Module[{tmp},
	tmp = PrintWell@expr;
	tmp = invLap@tmp;

	(* Same pert - 4 derivatives - 1 *)
	tmp = tmp //.MakeRule[{invLap[PD[-j]@PD[-i]@pertchi[LI[1]] PD[j]@PD[i]@pertchi[LI[1]]], PD[i]@pertchi[LI[1]] PD[-i]@pertchi[LI[1]]/2 - invLap[PD[i]@Lap@pertchi[LI[1]] PD[-i]@pertchi[LI[1]]]}, MetricOn->All];
	tmp = tmp //.MakeRule[{invLap[PD[-j]@PD[-i]@pertchi[LI[1]] PD[i]@PD[j]@pertchi[LI[1]]], PD[i]@pertchi[LI[1]] PD[-i]@pertchi[LI[1]]/2 - invLap[PD[i]@Lap@pertchi[LI[1]] PD[-i]@pertchi[LI[1]]]}, MetricOn->All];
	tmp = tmp //.MakeRule[{invLap[PD[-j]@PD[-i]@pertphi[LI[1]] PD[j]@PD[i]@pertphi[LI[1]]], PD[i]@pertphi[LI[1]] PD[-i]@pertphi[LI[1]]/2 - invLap[PD[i]@Lap@pertphi[LI[1]] PD[-i]@pertphi[LI[1]]]}, MetricOn->All];
	tmp = tmp //.MakeRule[{invLap[PD[-j]@PD[-i]@pertphi[LI[1]] PD[i]@PD[j]@pertphi[LI[1]]], PD[i]@pertphi[LI[1]] PD[-i]@pertphi[LI[1]]/2 - invLap[PD[i]@Lap@pertphi[LI[1]] PD[-i]@pertphi[LI[1]]]}, MetricOn->All];
	tmp = tmp //.MakeRule[{invLap[PD[-j]@PD[-i]@pertpsi[LI[1]] PD[j]@PD[i]@pertpsi[LI[1]]], PD[i]@pertpsi[LI[1]] PD[-i]@pertpsi[LI[1]]/2 - invLap[PD[i]@Lap@pertpsi[LI[1]] PD[-i]@pertpsi[LI[1]]]}, MetricOn->All];
	tmp = tmp //.MakeRule[{invLap[PD[-j]@PD[-i]@pertpsi[LI[1]] PD[i]@PD[j]@pertpsi[LI[1]]], PD[i]@pertpsi[LI[1]] PD[-i]@pertpsi[LI[1]]/2 - invLap[PD[i]@Lap@pertpsi[LI[1]] PD[-i]@pertpsi[LI[1]]]}, MetricOn->All];

	(* Same pert - 4 derivatives - 2 *)
	tmp = tmp //.MakeRule[{invLap[PD[-i]@pertchi[LI[1]] PD[i]@Lap@pertchi[LI[1]]], pertchi[LI[1]] Lap@pertchi[LI[1]]/2 - invLap[Lap@pertchi[LI[1]]^2]/2 - invLap[pertchi[LI[1]] Lap@Lap@pertchi[LI[1]]]/2}, MetricOn->All];
	tmp = tmp //.MakeRule[{invLap[PD[-i]@pertchi[LI[1]] Lap@PD[i]@pertchi[LI[1]]], pertchi[LI[1]] Lap@pertchi[LI[1]]/2 - invLap[Lap@pertchi[LI[1]]^2]/2 - invLap[pertchi[LI[1]] Lap@Lap@pertchi[LI[1]]]/2}, MetricOn->All];
	tmp = tmp //.MakeRule[{invLap[PD[-i]@pertphi[LI[1]] PD[i]@Lap@pertphi[LI[1]]], pertphi[LI[1]] Lap@pertphi[LI[1]]/2 - invLap[Lap@pertphi[LI[1]]^2]/2 - invLap[pertphi[LI[1]] Lap@Lap@pertphi[LI[1]]]/2}, MetricOn->All];
	tmp = tmp //.MakeRule[{invLap[PD[-i]@pertphi[LI[1]] Lap@PD[i]@pertphi[LI[1]]], pertphi[LI[1]] Lap@pertphi[LI[1]]/2 - invLap[Lap@pertphi[LI[1]]^2]/2 - invLap[pertphi[LI[1]] Lap@Lap@pertphi[LI[1]]]/2}, MetricOn->All];
	tmp = tmp //.MakeRule[{invLap[PD[-i]@pertpsi[LI[1]] PD[i]@Lap@pertpsi[LI[1]]], pertpsi[LI[1]] Lap@pertpsi[LI[1]]/2 - invLap[Lap@pertpsi[LI[1]]^2]/2 - invLap[pertpsi[LI[1]] Lap@Lap@pertpsi[LI[1]]]/2}, MetricOn->All];
	tmp = tmp //.MakeRule[{invLap[PD[-i]@pertpsi[LI[1]] Lap@PD[i]@pertpsi[LI[1]]], pertpsi[LI[1]] Lap@pertpsi[LI[1]]/2 - invLap[Lap@pertpsi[LI[1]]^2]/2 - invLap[pertpsi[LI[1]] Lap@Lap@pertpsi[LI[1]]]/2}, MetricOn->All];

	(* Two perts - 4 derivatives - 1 *)
	tmp = tmp //.MakeRule[{invLap[PD[-j]@PD[-i]@pertchi[LI[1]] PD[j]@PD[i]@pertphi[LI[1]]], PD[i]@pertchi[LI[1]] PD[-i]@pertphi[LI[1]]/2 - invLap[PD[i]@Lap@pertchi[LI[1]] PD[-i]@pertphi[LI[1]]]/2 - invLap[PD[i]@Lap@pertphi[LI[1]] PD[-i]@pertchi[LI[1]]]/2}, MetricOn->All];
	tmp = tmp //.MakeRule[{invLap[PD[-j]@PD[-i]@pertchi[LI[1]] PD[i]@PD[j]@pertphi[LI[1]]], PD[i]@pertchi[LI[1]] PD[-i]@pertphi[LI[1]]/2 - invLap[PD[i]@Lap@pertchi[LI[1]] PD[-i]@pertphi[LI[1]]]/2 - invLap[PD[i]@Lap@pertphi[LI[1]] PD[-i]@pertchi[LI[1]]]/2}, MetricOn->All];
	tmp = tmp //.MakeRule[{invLap[PD[-j]@PD[-i]@pertchi[LI[1]] PD[j]@PD[i]@pertpsi[LI[1]]], PD[i]@pertchi[LI[1]] PD[-i]@pertpsi[LI[1]]/2 - invLap[PD[i]@Lap@pertchi[LI[1]] PD[-i]@pertpsi[LI[1]]]/2 - invLap[PD[i]@Lap@pertpsi[LI[1]] PD[-i]@pertchi[LI[1]]]/2}, MetricOn->All];
	tmp = tmp //.MakeRule[{invLap[PD[-j]@PD[-i]@pertchi[LI[1]] PD[i]@PD[j]@pertpsi[LI[1]]], PD[i]@pertchi[LI[1]] PD[-i]@pertpsi[LI[1]]/2 - invLap[PD[i]@Lap@pertchi[LI[1]] PD[-i]@pertpsi[LI[1]]]/2 - invLap[PD[i]@Lap@pertpsi[LI[1]] PD[-i]@pertchi[LI[1]]]/2}, MetricOn->All];
	tmp = tmp //.MakeRule[{invLap[PD[-j]@PD[-i]@pertphi[LI[1]] PD[j]@PD[i]@pertpsi[LI[1]]], PD[i]@pertphi[LI[1]] PD[-i]@pertpsi[LI[1]]/2 - invLap[PD[i]@Lap@pertphi[LI[1]] PD[-i]@pertpsi[LI[1]]]/2 - invLap[PD[i]@Lap@pertpsi[LI[1]] PD[-i]@pertphi[LI[1]]]/2}, MetricOn->All];
	tmp = tmp //.MakeRule[{invLap[PD[-j]@PD[-i]@pertphi[LI[1]] PD[i]@PD[j]@pertpsi[LI[1]]], PD[i]@pertphi[LI[1]] PD[-i]@pertpsi[LI[1]]/2 - invLap[PD[i]@Lap@pertphi[LI[1]] PD[-i]@pertpsi[LI[1]]]/2 - invLap[PD[i]@Lap@pertpsi[LI[1]] PD[-i]@pertphi[LI[1]]]/2}, MetricOn->All];

	(* Two perts - 4 derivatives - 2 *)
	tmp = tmp //.MakeRule[{invLap[PD[-i]@pertchi[LI[1]] PD[i]@Lap@pertphi[LI[1]]], pertchi[LI[1]] Lap@pertphi[LI[1]]/2 - invLap[Lap@pertchi[LI[1]] Lap@pertphi[LI[1]]]/2 - invLap[pertchi[LI[1]] Lap@Lap@pertphi[LI[1]]]/2}, MetricOn->All];
	tmp = tmp //.MakeRule[{invLap[PD[-i]@pertchi[LI[1]] Lap@PD[i]@pertphi[LI[1]]], pertchi[LI[1]] Lap@pertphi[LI[1]]/2 - invLap[Lap@pertchi[LI[1]] Lap@pertphi[LI[1]]]/2 - invLap[pertchi[LI[1]] Lap@Lap@pertphi[LI[1]]]/2}, MetricOn->All];
	tmp = tmp //.MakeRule[{invLap[PD[-i]@pertchi[LI[1]] PD[i]@Lap@pertpsi[LI[1]]], pertchi[LI[1]] Lap@pertpsi[LI[1]]/2 - invLap[Lap@pertchi[LI[1]] Lap@pertpsi[LI[1]]]/2 - invLap[pertchi[LI[1]] Lap@Lap@pertpsi[LI[1]]]/2}, MetricOn->All];
	tmp = tmp //.MakeRule[{invLap[PD[-i]@pertchi[LI[1]] Lap@PD[i]@pertpsi[LI[1]]], pertchi[LI[1]] Lap@pertpsi[LI[1]]/2 - invLap[Lap@pertchi[LI[1]] Lap@pertpsi[LI[1]]]/2 - invLap[pertchi[LI[1]] Lap@Lap@pertpsi[LI[1]]]/2}, MetricOn->All];
	tmp = tmp //.MakeRule[{invLap[PD[-i]@pertphi[LI[1]] PD[i]@Lap@pertpsi[LI[1]]], pertphi[LI[1]] Lap@pertpsi[LI[1]]/2 - invLap[Lap@pertphi[LI[1]] Lap@pertpsi[LI[1]]]/2 - invLap[pertphi[LI[1]] Lap@Lap@pertpsi[LI[1]]]/2}, MetricOn->All];
	tmp = tmp //.MakeRule[{invLap[PD[-i]@pertphi[LI[1]] Lap@PD[i]@pertpsi[LI[1]]], pertphi[LI[1]] Lap@pertpsi[LI[1]]/2 - invLap[Lap@pertphi[LI[1]] Lap@pertpsi[LI[1]]]/2 - invLap[pertphi[LI[1]] Lap@Lap@pertpsi[LI[1]]]/2}, MetricOn->All];
	tmp = tmp //.MakeRule[{invLap[PD[-i]@pertphi[LI[1]] PD[i]@Lap@pertchi[LI[1]]], pertphi[LI[1]] Lap@pertchi[LI[1]]/2 - invLap[Lap@pertphi[LI[1]] Lap@pertchi[LI[1]]]/2 - invLap[pertphi[LI[1]] Lap@Lap@pertchi[LI[1]]]/2}, MetricOn->All];
	tmp = tmp //.MakeRule[{invLap[PD[-i]@pertphi[LI[1]] Lap@PD[i]@pertchi[LI[1]]], pertphi[LI[1]] Lap@pertchi[LI[1]]/2 - invLap[Lap@pertphi[LI[1]] Lap@pertchi[LI[1]]]/2 - invLap[pertphi[LI[1]] Lap@Lap@pertchi[LI[1]]]/2}, MetricOn->All];
	tmp = tmp //.MakeRule[{invLap[PD[-i]@pertpsi[LI[1]] PD[i]@Lap@pertphi[LI[1]]], pertpsi[LI[1]] Lap@pertphi[LI[1]]/2 - invLap[Lap@pertpsi[LI[1]] Lap@pertphi[LI[1]]]/2 - invLap[pertpsi[LI[1]] Lap@Lap@pertphi[LI[1]]]/2}, MetricOn->All];
	tmp = tmp //.MakeRule[{invLap[PD[-i]@pertpsi[LI[1]] Lap@PD[i]@pertphi[LI[1]]], pertpsi[LI[1]] Lap@pertphi[LI[1]]/2 - invLap[Lap@pertpsi[LI[1]] Lap@pertphi[LI[1]]]/2 - invLap[pertpsi[LI[1]] Lap@Lap@pertphi[LI[1]]]/2}, MetricOn->All];
	tmp = tmp //.MakeRule[{invLap[PD[-i]@pertpsi[LI[1]] PD[i]@Lap@pertchi[LI[1]]], pertpsi[LI[1]] Lap@pertchi[LI[1]]/2 - invLap[Lap@pertpsi[LI[1]] Lap@pertchi[LI[1]]]/2 - invLap[pertpsi[LI[1]] Lap@Lap@pertchi[LI[1]]]/2}, MetricOn->All];
	tmp = tmp //.MakeRule[{invLap[PD[-i]@pertpsi[LI[1]] Lap@PD[i]@pertchi[LI[1]]], pertpsi[LI[1]] Lap@pertchi[LI[1]]/2 - invLap[Lap@pertpsi[LI[1]] Lap@pertchi[LI[1]]]/2 - invLap[pertpsi[LI[1]] Lap@Lap@pertchi[LI[1]]]/2}, MetricOn->All];

	tmp = tmp // Expand // SVTExpand;
	tmp = tmp // UnPrintWell // ReplaceDummies;
	tmp
]


(* ::Subsection::Closed:: *)
(*RunIf*)


SetAttributes[RunIf, HoldRest]
SetAttributes[RunIfElse, HoldRest]

RunIf[condition_, innames_, outnames_, codeif_] := RunIfElse[condition, innames, outnames, codeif, Print["Skipping evaluation!"];]
RunIf[innames_, outnames_, codeif_] := RunIfElse[True, innames, outnames, codeif, Print["Skipping evaluation!"];]

RunIfElse[innames_, outnames_, codeif_, codeelse_] := RunIfElse[True, innames, outnames, codeif, codeelse]

RunIfElse[condition_, innames_, outnames_, codeif_, codeelse_] := Module[{allin, allout},
	(* Check that input names are all defined *)
	allin = AllTrue[innames, ValueQ];
	(* Check if output names are all defined *)
	If[outnames == {},
		allout = False;,
		allout = AllTrue[outnames, ValueQ];	
	];

	(* Evaluate only if all input is defined and not all output is calculated *)
	If[condition && allin && Not@allout,
		codeif;,
		codeelse;
	];
]
