import type { MDXComponents } from "mdx/types";
import { Sql } from "@/components/sql-example";
import { Komut } from "@/components/command-example";
import { SqlCode } from "@/components/sql-code";
import { Senaryo, Zihin, Tuzak, Ozet, Mulakat, Kaynak, Derin } from "@/components/blocks";
import { Baslik, Gezinti } from "@/components/lesson-head";
import {
  Pipeline,
  TokenViewer,
  CaseFolding,
  ByteMeter,
  StringAnatomy,
  NumberLadder,
  PrecedenceBoxes,
  PrecedenceLadder,
  SpecialChars,
} from "@/components/visuals/lexical";
import {
  ExpressionMap,
  AggregateFunnel,
  GroupVsWindow,
  WindowFrame,
  ArraySlicer,
  SubqueryShapes,
  CollationCompare,
  PlanVsRun,
} from "@/components/visuals/expressions";
import { CallNotations, OrderRule } from "@/components/visuals/calls";
import { SheetVsTable, TypeGate, HeapOrder } from "@/components/visuals/tables";
import { DefaultFill, WhenEvaluated } from "@/components/visuals/defaults";
import { IdentityMatrix } from "@/components/visuals/identity";
import { StoredVsVirtual } from "@/components/visuals/generated";
import { DeleteRipple, HotelTimeline } from "@/components/visuals/constraints";
import { RowVersions } from "@/components/visuals/system";
import { TemporalCoverage } from "@/components/visuals/temporal";
import { AlterCost } from "@/components/visuals/alter";
import { PrivilegeMatrix } from "@/components/visuals/privileges";
import { RlsPlayground } from "@/components/visuals/rls";
import { SearchPathLab } from "@/components/visuals/search-path";
import { InheritanceTree } from "@/components/visuals/inheritance";
import { PruningMap } from "@/components/visuals/pruning";
import { FdwPushdown } from "@/components/visuals/pushdown";
import { ObjectMap } from "@/components/visuals/objects";
import { DependencyNet } from "@/components/visuals/dependency";
import { InsertRow } from "@/components/visuals/insert-row";
import { UpdateDiff } from "@/components/visuals/update-diff";
import { DeleteFilter } from "@/components/visuals/delete-filter";
import { ReturningOldNew } from "@/components/visuals/returning-old-new";
import { QueryStages } from "@/components/visuals/query-stages";
import { JoinExplorer } from "@/components/visuals/join-explorer";
import { DistinctPicker } from "@/components/visuals/distinct-picker";
import { SetOps } from "@/components/visuals/set-ops";
import { SortBuilder } from "@/components/visuals/sort-builder";
import { PageDrift } from "@/components/visuals/page-drift";
import { ValuesTypes } from "@/components/visuals/values-types";
import { RecursionSteps } from "@/components/visuals/recursion-steps";
import { TypePicker } from "@/components/visuals/type-picker";
import { FloatSum } from "@/components/visuals/float-sum";
import { TimeZones } from "@/components/visuals/time-zones";

// Everything here can be used in any .mdx page without an import.
const components: MDXComponents = {
  Sql,
  Komut,
  SqlCode,
  Senaryo,
  Zihin,
  Tuzak,
  Ozet,
  Mulakat,
  Kaynak,
  Derin,
  Baslik,
  Gezinti,
  Pipeline,
  TokenViewer,
  CaseFolding,
  ByteMeter,
  StringAnatomy,
  NumberLadder,
  PrecedenceBoxes,
  PrecedenceLadder,
  SpecialChars,
  ExpressionMap,
  AggregateFunnel,
  GroupVsWindow,
  WindowFrame,
  ArraySlicer,
  SubqueryShapes,
  CollationCompare,
  PlanVsRun,
  CallNotations,
  OrderRule,
  SheetVsTable,
  TypeGate,
  HeapOrder,
  DefaultFill,
  WhenEvaluated,
  IdentityMatrix,
  StoredVsVirtual,
  DeleteRipple,
  HotelTimeline,
  RowVersions,
  TemporalCoverage,
  AlterCost,
  PrivilegeMatrix,
  RlsPlayground,
  SearchPathLab,
  InheritanceTree,
  PruningMap,
  FdwPushdown,
  ObjectMap,
  DependencyNet,
  InsertRow,
  UpdateDiff,
  DeleteFilter,
  ReturningOldNew,
  QueryStages,
  JoinExplorer,
  DistinctPicker,
  SetOps,
  SortBuilder,
  PageDrift,
  ValuesTypes,
  RecursionSteps,
  TypePicker,
  FloatSum,
  TimeZones,
};

export function useMDXComponents(): MDXComponents {
  return components;
}
