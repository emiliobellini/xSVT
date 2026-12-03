(* Batch execution, progress and restart. *)
Options[Listify] = {ListMethod -> "All", PartLength -> 1000, CollectVars -> {},
	CheckpointDirectory -> None, CheckpointContext -> None, ProgressInterval -> 60, Verbose -> False};
Options[SVTExpand] = Join[{ListMethod -> Automatic}, Options[xSVTUtilities`expandBatch],
	DeleteCases[Options[Listify], HoldPattern[ListMethod -> _]]];

Begin["xSVTUtilities`"];
coreVersion = FileHash /@ Sort[FileNames["*.wl", FileNameJoin[{$CodeDirectory, "Core"}]]];
SetAttributes[cacheDirectory, HoldRest];
cacheDirectory[None, _] := None;
cacheDirectory[root_String, key_] := Module[{dir},
	dir = FileNameJoin[{root, IntegerString[Hash[key, "SHA256"], 16, 64]}];
	If[!DirectoryQ[dir], Quiet@CreateDirectory[dir, CreateIntermediateDirectories -> True]];
	If[!DirectoryQ[dir], Message[checkpoint::io, dir]; Abort[]];
	dir
];
cacheDirectory[root_, _] := (Message[checkpoint::directory, root]; Abort[]);
checkpoint::directory = "CheckpointDirectory must be None or a directory path, received `1`.";
checkpoint::io = "Cannot read or commit checkpoint `1`.";
(* WXF stores expressions, but xAct registers generated dummy indices with
   upvalues. Restore those registrations before evaluating the expression. *)
pack[value_] := Module[{held = HoldComplete[value], indices},
	indices = DeleteDuplicates@Cases[held,
		s_Symbol /; StringContainsQ[SymbolName[s], "$"] && TrueQ[AbstractIndexQ[s]],
		Infinity, Heads -> True];
	{({#, UpValues[#]} & /@ indices), held}
];
unpack[{indices_List, held_HoldComplete}] := (
	Scan[Function[pair, With[{index = First[pair], definitions = Last[pair]},
		If[!TrueQ[AbstractIndexQ[index]], UpValues[index] = definitions]]], indices];
	ReleaseHold[held]
);
unpack[_] := $Failed;

SetAttributes[checkpoint, HoldRest];
checkpoint[None, _, work_] := Module[{value = work},
	If[value === $Failed || value === $Aborted || FailureQ[value], Abort[]]; value
];
checkpoint[dir_String, name_, work_] := Module[{file, tmp, result},
	file = FileNameJoin[{dir, IntegerString[Hash[name, "SHA256"], 16, 64] <> ".wxf"}];
	If[FileExistsQ[file],
		result = unpack[Import[file, "WXF"]];
		If[result === $Failed, Message[checkpoint::io, file]; Abort[]];
		Return[result]
	];
	result = work;
	If[MemberQ[{$Failed, $Aborted}, result] || FailureQ[result], Abort[]];
	tmp = file <> "." <> CreateUUID[];
	If[Export[tmp, pack[result], "WXF"] === $Failed, Message[checkpoint::io, file]; Abort[]];
	If[Quiet[RenameFile[tmp, file]] === $Failed,
		If[FileExistsQ[file], DeleteFile[tmp]; Return[checkpoint[dir, name, Abort[]]]];
		Message[checkpoint::io, file]; Abort[]
	];
	result
];

(* xAct's MakeRule gives bound dummy indices kernel-specific $ suffixes.
   Keep the actual rules intact; normalize those names only in the disk key. *)
ruleFingerprint[table_] := With[{key = Hash[table, "SHA256"]},
	If[KeyExistsQ[ruleHashes, key], ruleHashes[key],
		Module[{held = HoldComplete[table], indices, replacements, digest},
			indices = DeleteDuplicates@Cases[held,
				s_Symbol /; StringMatchQ[SymbolName[s], __ ~~ "$" ~~ DigitCharacter..] &&
					TrueQ[AbstractIndexQ[s]], Infinity, Heads -> True];
			replacements = MapIndexed[Function[{s, pos}, s -> Symbol[
				"xSVTCheckpointIndices`" <> StringReplace[SymbolName[s],
					RegularExpression["\\$[0-9]+$"] -> ""] <> "$" <> IntegerString[First[pos]]]],
				indices];
			digest = Hash[held /. Dispatch[replacements], "SHA256"];
			AssociateTo[ruleHashes, key -> digest]; digest]]
];
ruleHashes = <||>;

environment[context_, rules_] := {coreVersion, $Version, $Theory, $Metric, $ScalarPertsQ,
	$VectorPertsQ, $TensorPertsQ, $Assumptions, Options[GlobalOptionsSVT], context,
	ruleFingerprint[rules], ruleFingerprint[Global`$StressEnergyDecomposition], Options[ToCanonical], Options[MakeRule]};

(* Bound adaptive batches by the requested ceiling. Save the next width with
   each result, so a resumed calculation follows the same partition. *)
adaptiveBatches[fun_, terms_, args_, ceiling_, dir_, label_, verbose_, interval_] := Module[
	{start = 1, total = Length[terms], width = Min[32, ceiling], stop, part, entry,
	 elapsed, growth, last = AbsoluteTime[], pieces, value, batchTag},
	If[verbose, Print[label, ": ", total, " terms"]];
	pieces = Reap[While[start <= total,
		stop = Min[total, start + width - 1];
		entry = checkpoint[dir, "terms-" <> IntegerString[start],
			part = Total[terms[[start ;; stop]]];
			{elapsed, value} = AbsoluteTiming[fun[part, Sequence @@ args]];
			If[value === $Failed || value === $Aborted || FailureQ[value], Abort[]];
			growth = Max[1, ByteCount[value]/Max[1, ByteCount[part]]];
			{value, Clip[Round[width Min[2, 5/Max[elapsed, 0.001], 16/growth]], {1, ceiling}], stop}];
		Sow[First[entry], batchTag]; width = entry[[2]]; start = Last[entry] + 1;
		If[verbose && AbsoluteTime[] - last >= interval && start <= total,
			Print[label, ": ", start - 1, "/", total, " terms"]; last = AbsoluteTime[]]
	], batchTag][[2]];
	If[verbose, Print[label, ": completed ", total, " terms"]];
	Total[First[pieces]]
];

batches[fun_, expr_, args_, settings_, dir_, label_] := Module[
	{method, size, groups, count, last, start, verbose, interval, unit, n, done = 0, restored = 0},
	{method, size, verbose, interval} = {ListMethod, PartLength, Verbose, ProgressInterval} /. settings;
	If[!MemberQ[{"All","Part","SamePerts","Collect","Adaptive"}, method] ||
		!IntegerQ[size] || size < 1 || !TrueQ[interval >= 0], Message[Listify::settings, settings]; Abort[]];
	checkpoint[dir, "result",
		If[method === "Adaptive",
			adaptiveBatches[fun, If[Head[expr] === Plus, List @@ expr, {expr}], args,
				size, dir, label, verbose, interval],
		groups = ListifyExpr[expr, method, size, CollectVars /. settings];
		count = Length[groups]; start = last = AbsoluteTime[];
		unit = If[method === "SamePerts", " groups", " batches"];
		If[TrueQ[verbose], Print[label, ": ", count, unit]];
		Do[
			If[count === 1,
				groups[[n]] = checkpoint[None, "", fun[groups[[n]], Sequence @@ args]],
				restored++;
				groups[[n]] = checkpoint[dir, IntegerString[n], restored--; fun[groups[[n]], Sequence @@ args]]];
			done++;
			If[TrueQ[verbose] && AbsoluteTime[] - last >= interval && done < count,
				Print[label, ": ", done, "/", count, unit]; last = AbsoluteTime[]],
			{n, count}];
		If[TrueQ[verbose], Print[label, ": completed ", count, unit, " (", restored, " restored) in ", Round[AbsoluteTime[] - start], " s"]];
		Total[groups]]
	]
];
Listify::settings = "Invalid batch settings: `1`.";
End[];

Listify[fun_, expr_, args_List, opts:OptionsPattern[]] := Module[{settings, dir},
	settings = Join[Flatten[{opts}], Options[Listify]];
	dir = xSVTUtilities`cacheDirectory[OptionValue[CheckpointDirectory],
		{xSVTUtilities`environment[OptionValue[CheckpointContext], $SVTDecompositionRules],
		 fun, expr, args, FilterRules[settings, {ListMethod, PartLength, CollectVars}]}];
	xSVTUtilities`batches[fun, expr, args, settings, dir, ToString[fun]]
];

SVTExpand[expr_, opts:OptionsPattern[{SVTExpand, GlobalOptionsSVT}]] := Module[
	{settings, args, dir, method, size, result, run},
	settings = Join[Flatten[{opts}], Options[SVTExpand], Options[GlobalOptionsSVT]];
	args = FilterRules[settings, Join[Options[xSVTUtilities`expandBatch], Options[GlobalOptionsSVT]]];
	size = OptionValue[PartLength]; method = OptionValue[ListMethod];
	If[!IntegerQ[size] || size < 1, Message[Listify::settings, settings]; Abort[]];
	dir = xSVTUtilities`cacheDirectory[OptionValue[CheckpointDirectory],
		{xSVTUtilities`environment[OptionValue[CheckpointContext], ToExpression[OptionValue[DecompositionRules]]],
		 SVTExpand, expr, args, method, size, OptionValue[CollectVars]}];
	run[input_, pass_, name_] := xSVTUtilities`batches[xSVTUtilities`expandBatch, input,
		Prepend[args, Verbose -> False], Prepend[settings, ListMethod -> pass],
		xSVTUtilities`cacheDirectory[dir, name], "SVTExpand " <> name];
	xSVTUtilities`checkpoint[dir, "expanded",
		If[method === Automatic,
			(* Reduce bulky groups locally, then regroup globally if expansion
			   revealed different fields (for example a derived pi rule). *)
			Module[{groups, changed = False, group, key, value, terms, k, last = AbsoluteTime[]},
				groups = xSVTUtilities`ListifyExpr[expr, "SamePerts", size, {}];
				If[OptionValue[Verbose], Print["SVTExpand: ", Length[groups], " groups"]];
				Do[
					group = groups[[k]];
					value = If[Head[group] === Plus && Length[group] > size,
						run[group, "Adaptive", "group-" <> IntegerString[k]],
						xSVTUtilities`checkpoint[dir, "group-" <> IntegerString[k],
							xSVTUtilities`expandBatch[group, Verbose -> False, Sequence @@ args]]];
					key = xSVTUtilities`perturbationKey[If[Head[group] === Plus, First[group], group]];
					terms = If[Head[value] === Plus, List @@ value, {value}];
					If[(Head[group] === Plus && Length[group] > size) ||
						AnyTrue[terms, xSVTUtilities`perturbationKey[#] =!= key &], changed = True];
					If[OptionValue[Verbose] && AbsoluteTime[] - last >= OptionValue[ProgressInterval],
						Print["SVTExpand: ", k, "/", Length[groups], " groups"]; last = AbsoluteTime[]];
					groups[[k]] = value, {k, Length[groups]}];
				If[OptionValue[Verbose], Print["SVTExpand: completed ", Length[groups], " groups"]];
				result = Total[groups];
				If[changed, run[result, "SamePerts", "final groups"], result]],
			If[method === {"Part","SamePerts"},
				result = run[expr, "Part", "fixed-size pass"];
				run[result, "SamePerts", "final groups"],
				run[expr, method, ToString[method]]]]
	]
];

Get[FileNameJoin[{$CodeDirectory, "Core", "building_blocks.wl"}]];

Options[SVTDecomposition] = DeleteDuplicatesBy[Join[
	{ComponentSplits -> Automatic, StageOptions -> <||>, PrepareRules -> True,
	 SVTPerturbationQ -> True, GRToBuildingBlocksQ -> True, SplitSpaceTimeQ -> True,
	 SVTExpandQ -> True, StoreResultQ -> False, StorePosition -> Automatic, StoreName -> None},
	Options[SVTExpand], Options[GRToBuildingBlocks], Options[SplitAndExpand],
	Options[GlobalOptionsSVT]], First];

Begin["xSVTUtilities`"];
defaultSplits[expr_] := Module[{indices = UpIndex /@ (List @@ IndicesOf[Free][expr])},
	Switch[Length[indices],
		0, {},
		1, Map[Thread[indices -> #] &, <|"0" -> {Global`a}, "i" -> {Global`i}|>],
		2, Map[Thread[indices -> #] &, <|"00" -> {Global`a,Global`b},
			"0i" -> {Global`a,Global`i}, "ij" -> {Global`i,Global`j}|>],
		_, Message[SVTDecomposition::splits]; Abort[]]
];
SVTDecomposition::splits = "Specify ComponentSplits for this tensor.";
validSplit[split_, indices_] := MatchQ[split, {(_Rule | _RuleDelayed)...}] &&
	Sort[First /@ split] === Sort[indices] && DuplicateFreeQ[Last /@ split];
orderTensor[t_, 0] := t;
orderTensor[t_, n_] := Symbol["Global`pert" <> SymbolName[Head[t]]] @@ Prepend[List @@ t, LI[n]];

ruleFamily[t_, aliases_, result_, n_] := Module[{right, lhs, partners},
	lhs = orderTensor[t, n];
	right = Times @@ (timevec /@ (List @@ IndicesOf[Free,Global`TangentM1][t]));
	right = ScreenDollarIndices@ReplaceDummies@Expand[right result];
	partners = Prepend[aliases, {t, 1}];
	Flatten[Map[Function[pair, With[{l = orderTensor[First[pair], n], r = Last[pair] right},
		MakeRule[{l, r}, Evaluate -> True]]], partners], 1]
];

(* The order in the catalogue is topological: e.g. Ricci scalar uses Ricci and Riemann. *)
neededBlocks[expr_] := Module[{required = {}, h, names = Join[geometry, scalarBlocks]},
	Do[If[!FreeQ[expr, h] || AnyTrue[required, !FreeQ[components[#][[All, 1]], h] &],
		PrependTo[required, h]], {h, Reverse[names]}];
	required
];
End[];

Begin["xSVTUtilities`"];

pipeline[expr_, order_, splits_, settings_, dir_, equationQ_, loadConnection_:Function[{}, Null]] := Module[
	{current, run, component, splitter, overrides, method, label, common, prepare},
	overrides = StageOptions /. settings;
	If[!AssociationQ[overrides], Message[Listify::settings, overrides]; Abort[]];
	label = $Theory <> " PT" <> ToString[order] <> " ";
	prepare = equationQ && TrueQ[PrepareRules /. settings];
	splitter = If[order >= 2 && equationQ, SplitAndExpand, SplitSpaceTime];
	run[stage_, input_, positional_, name_, extra_:{}] := Module[{local, batch, args, folder},
		local = Join[Lookup[overrides, stage, {}], extra, settings];
		folder = cacheDirectory[dir, name];
		If[stage === SVTExpand,
			Return[SVTExpand[input, CheckpointDirectory -> folder,
				Sequence @@ FilterRules[local, Join[Options[SVTExpand], Options[GlobalOptionsSVT]]]]]];
		method = ListMethod /. local;
		If[method === Automatic,
			method = If[Head[input] === Plus && Length[input] > (PartLength /. local), "Adaptive", "All"]];
		batch = Prepend[local, ListMethod -> method];
		args = Join[positional, {Verbose -> False},
			FilterRules[local, Join[Options[stage], Options[GlobalOptionsSVT]]]];
		batches[stage, input, args, batch, folder, label <> name]
	];
	common = checkpoint[dir, "common",
		current = Expand[expr //. Global`$StressEnergyDecomposition];
		If[order > 0 && TrueQ[SVTPerturbationQ /. settings],
			current = run[SVTPerturbation, current, {order}, "perturb"]];
		If[TrueQ[GRToBuildingBlocksQ /. settings],
			current = run[GRToBuildingBlocks, current,
				{CovDOfMetric[Metric4D /. settings]}, "building-blocks",
				If[prepare && order >= 2, {ToMetric -> False}, {}]]];
		If[prepare && order >= 2,
			current = current /. Global`ChristoffelCD -> Global`ChristoffelCDP;
			current = current /. p_[LI[n_]]^power_ :> Scalar[p[LI[n]]]^power];
		current
	];
	If[prepare && order >= 2 && !FreeQ[common, Global`ChristoffelCDP], loadConnection[]];
	component[split_, name_] := checkpoint[dir, "component-" <> name,
		current = common;
		If[TrueQ[SplitSpaceTimeQ /. settings],
			current = run[splitter, current, {split}, name <> "-split",
				If[splitter === SplitAndExpand, {Nsplits -> 1}, {}]]];
		If[TrueQ[SVTExpandQ /. settings], current = run[SVTExpand, current, {}, name <> "-expand"]];
		current
	];
	checkpoint[dir, "equation",
		If[AssociationQ[splits], Association@KeyValueMap[#1 -> component[#2, ToString[#1]] &, splits],
			component[splits, "single"]]]
];

familyCache = <||>;
prepareFamilies[blocks_, order_, settings_, root_, context_] := Module[
	{key, dir, rules, local, result, componentDir, spec, position, head, n},
	local = Join[{PrepareRules -> False, SVTPerturbationQ -> True, GRToBuildingBlocksQ -> True,
		SplitSpaceTimeQ -> True, SVTExpandQ -> True, ToMetric -> True}, settings];
	Do[
		position = n + 1;
		If[Length[activeRules[[2]]] < position, AppendTo[activeRules[[2]], {}]];
		Do[
			key = Hash[{root, context, head, n}];
			If[!KeyExistsQ[familyCache, key],
				dir = cacheDirectory[root, {"rules", key}];
				rules = checkpoint[dir, "rules", Flatten[Table[
					componentDir = cacheDirectory[dir, spec[[3]]];
					checkpoint[componentDir, "component-rules",
						result = pipeline[spec[[1]], n, spec[[2]], local, componentDir, False];
						ruleFamily[spec[[3]], spec[[4]], result, n]],
					{spec, components[head]}], 1]];
				AssociateTo[familyCache, key -> rules]];
			activeRules[[2,position]] = Join[activeRules[[2,position]], familyCache[key]],
			{head, blocks}],
		{n, 0, order}]
];

(* Track exactly which derived rules Core added. A new gauge/context starts
   from the caller's rules, even if the previous calculation used this kernel. *)
published = <||>;
baseTable[name_, table_] := Module[{state, old, baseline},
	state = Lookup[published, name, None];
	If[state === None, Return[table]];
	If[table === state["table"], Return[state["base"]]];
	old = Flatten[state["added"], 1];
	baseline = Select[#, !MemberQ[old, #] &] & /@ table[[2]];
	{table[[1]], baseline}
];
publish[name_, base_, table_, context_] := Module[{previous, combined, added},
	previous = Lookup[published, name, None];
	combined = table[[2]];
	If[AssociationQ[previous] && previous["context"] === context,
		combined = MapThread[DeleteDuplicates[Join[#1,#2]] &,
			{PadRight[combined, Max[Length[combined],Length[previous["table"][[2]]]], {{}}],
			 PadRight[previous["table"][[2]], Max[Length[combined],Length[previous["table"][[2]]]], {{}}]}, 1]];
	added = MapIndexed[Complement[#1, If[First[#2] <= Length[base[[2]]],
		base[[2,First[#2]]], {}]] &, combined];
	With[{value = {First[base], combined}},
		Function[s, s = value, HoldAll] @@ ToExpression[name, InputForm, Hold];
		AssociateTo[published, name -> <|"base" -> base, "table" -> value,
			"added" -> added, "context" -> context|>]]
];

decompose[expr_, order_, splits_, options_, equationQ_] := Module[
	{settings, root, context, dir, input, selected, blocks, result, name, pos, rules, table, base, prepare, indices, raw},
	settings = DeleteDuplicatesBy[Join[Flatten[options], Options[SVTDecomposition]], First];
	root = CheckpointDirectory /. settings;
	table = DecompositionRules /. settings;
	prepare = equationQ && TrueQ[PrepareRules /. settings];
	base = If[prepare, baseTable[table, ToExpression[table]], ToExpression[table]];
	context = {environment[CheckpointContext /. settings, base],
		DeleteCases[settings, HoldPattern[(Verbose | ProgressInterval | ComponentSplits | CheckpointDirectory) -> _]]};
	dir = cacheDirectory[root, {context, expr, order, splits, equationQ}];
	result = Block[{activeRules = base},
		settings = Prepend[settings, DecompositionRules -> "xSVTUtilities`activeRules"];
		input = expr;
		selected = If[splits === Automatic, defaultSplits[input], splits];
		If[TrueQ[SplitSpaceTimeQ /. settings],
			indices = UpIndex /@ (List @@ IndicesOf[Free][expr]);
			If[!If[AssociationQ[selected], AllTrue[Keys[selected], StringQ] && AllTrue[Values[selected], validSplit[#, indices] &],
				validSplit[selected, indices]], Message[SVTDecomposition::splits]; Abort[]]];
		If[prepare,
			declareBlocks[];
			input = checkpoint[dir, "covariant-blocks", abbreviate[Expand[expr //. Global`$StressEnergyDecomposition]]];
			blocks = neededBlocks[input];
			prepareFamilies[blocks, order, settings, root, context]];
		raw = pipeline[input, order, selected, settings, dir, equationQ,
			Function[{}, If[!MemberQ[blocks, Global`ChristoffelCDP],
				prepareFamilies[{Global`ChristoffelCDP}, order, settings, root, context]]]];
		If[prepare, publish[table, base, activeRules, context]];
		raw
	];
	If[TrueQ[StoreResultQ /. settings],
		name = StoreName /. settings; pos = Replace[StorePosition /. settings, Automatic -> order + 1];
		If[name === None || AssociationQ[result], Message[SVTDecomposition::store]; Abort[]];
		rules = ruleFamily[name, {}, result, 0];
		With[{symbol = ToExpression[table, InputForm, Hold]},
			Function[s, While[Length[s[[2]]] < pos, AppendTo[s[[2]], {}]];
				s[[2,pos]] = DeleteDuplicates@Join[s[[2,pos]], rules], HoldAll] @@ symbol]];
	result
];
End[];

SVTDecomposition::store = "StoreName requires one named tensor component.";
SVTDecomposition[expr_, n_Integer?NonNegative, opts:(_Rule | _RuleDelayed)...] :=
	xSVTUtilities`decompose[expr, n, ComponentSplits /. Join[{opts}, Options[SVTDecomposition]], {opts}, True];
SVTDecomposition[expr_, n_Integer?NonNegative, split_List, opts:OptionsPattern[]] :=
	xSVTUtilities`decompose[expr, n, split, {opts}, False];
