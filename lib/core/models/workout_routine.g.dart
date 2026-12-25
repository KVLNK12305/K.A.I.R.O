// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'workout_routine.dart';

// **************************************************************************
// IsarCollectionGenerator
// **************************************************************************

// coverage:ignore-file
// ignore_for_file: duplicate_ignore, non_constant_identifier_names, constant_identifier_names, invalid_use_of_protected_member, unnecessary_cast, prefer_const_constructors, lines_longer_than_80_chars, require_trailing_commas, inference_failure_on_function_invocation, unnecessary_parenthesis, unnecessary_raw_strings, unnecessary_null_checks, join_return_with_assignment, prefer_final_locals, avoid_js_rounded_ints, avoid_positional_boolean_parameters, always_specify_types, experimental_member_use

extension GetWorkoutRoutineCollection on Isar {
  IsarCollection<WorkoutRoutine> get workoutRoutines => this.collection();
}

const WorkoutRoutineSchema = CollectionSchema(
  name: r'WorkoutRoutine',
  id: 6259582389894500739,
  properties: {
    r'createdAt': PropertySchema(
      id: 0,
      name: r'createdAt',
      type: IsarType.dateTime,
    ),
    r'exercisesJson': PropertySchema(
      id: 1,
      name: r'exercisesJson',
      type: IsarType.stringList,
    ),
    r'name': PropertySchema(id: 2, name: r'name', type: IsarType.string),
    r'splitType': PropertySchema(
      id: 3,
      name: r'splitType',
      type: IsarType.string,
    ),
  },

  estimateSize: _workoutRoutineEstimateSize,
  serialize: _workoutRoutineSerialize,
  deserialize: _workoutRoutineDeserialize,
  deserializeProp: _workoutRoutineDeserializeProp,
  idName: r'id',
  indexes: {},
  links: {},
  embeddedSchemas: {},

  getId: _workoutRoutineGetId,
  getLinks: _workoutRoutineGetLinks,
  attach: _workoutRoutineAttach,
  version: '3.4.1',
);

int _workoutRoutineEstimateSize(
  WorkoutRoutine object,
  List<int> offsets,
  Map<Type, List<int>> allOffsets,
) {
  var bytesCount = offsets.last;
  bytesCount += 3 + object.exercisesJson.length * 3;
  {
    for (var i = 0; i < object.exercisesJson.length; i++) {
      final value = object.exercisesJson[i];
      bytesCount += value.length * 3;
    }
  }
  bytesCount += 3 + object.name.length * 3;
  bytesCount += 3 + object.splitType.length * 3;
  return bytesCount;
}

void _workoutRoutineSerialize(
  WorkoutRoutine object,
  IsarWriter writer,
  List<int> offsets,
  Map<Type, List<int>> allOffsets,
) {
  writer.writeDateTime(offsets[0], object.createdAt);
  writer.writeStringList(offsets[1], object.exercisesJson);
  writer.writeString(offsets[2], object.name);
  writer.writeString(offsets[3], object.splitType);
}

WorkoutRoutine _workoutRoutineDeserialize(
  Id id,
  IsarReader reader,
  List<int> offsets,
  Map<Type, List<int>> allOffsets,
) {
  final object = WorkoutRoutine();
  object.createdAt = reader.readDateTime(offsets[0]);
  object.exercisesJson = reader.readStringList(offsets[1]) ?? [];
  object.id = id;
  object.name = reader.readString(offsets[2]);
  object.splitType = reader.readString(offsets[3]);
  return object;
}

P _workoutRoutineDeserializeProp<P>(
  IsarReader reader,
  int propertyId,
  int offset,
  Map<Type, List<int>> allOffsets,
) {
  switch (propertyId) {
    case 0:
      return (reader.readDateTime(offset)) as P;
    case 1:
      return (reader.readStringList(offset) ?? []) as P;
    case 2:
      return (reader.readString(offset)) as P;
    case 3:
      return (reader.readString(offset)) as P;
    default:
      throw IsarError('Unknown property with id $propertyId');
  }
}

Id _workoutRoutineGetId(WorkoutRoutine object) {
  return object.id;
}

List<IsarLinkBase<dynamic>> _workoutRoutineGetLinks(WorkoutRoutine object) {
  return [];
}

void _workoutRoutineAttach(
  IsarCollection<dynamic> col,
  Id id,
  WorkoutRoutine object,
) {
  object.id = id;
}

extension WorkoutRoutineQueryWhereSort
    on QueryBuilder<WorkoutRoutine, WorkoutRoutine, QWhere> {
  QueryBuilder<WorkoutRoutine, WorkoutRoutine, QAfterWhere> anyId() {
    return QueryBuilder.apply(this, (query) {
      return query.addWhereClause(const IdWhereClause.any());
    });
  }
}

extension WorkoutRoutineQueryWhere
    on QueryBuilder<WorkoutRoutine, WorkoutRoutine, QWhereClause> {
  QueryBuilder<WorkoutRoutine, WorkoutRoutine, QAfterWhereClause> idEqualTo(
    Id id,
  ) {
    return QueryBuilder.apply(this, (query) {
      return query.addWhereClause(IdWhereClause.between(lower: id, upper: id));
    });
  }

  QueryBuilder<WorkoutRoutine, WorkoutRoutine, QAfterWhereClause> idNotEqualTo(
    Id id,
  ) {
    return QueryBuilder.apply(this, (query) {
      if (query.whereSort == Sort.asc) {
        return query
            .addWhereClause(
              IdWhereClause.lessThan(upper: id, includeUpper: false),
            )
            .addWhereClause(
              IdWhereClause.greaterThan(lower: id, includeLower: false),
            );
      } else {
        return query
            .addWhereClause(
              IdWhereClause.greaterThan(lower: id, includeLower: false),
            )
            .addWhereClause(
              IdWhereClause.lessThan(upper: id, includeUpper: false),
            );
      }
    });
  }

  QueryBuilder<WorkoutRoutine, WorkoutRoutine, QAfterWhereClause> idGreaterThan(
    Id id, {
    bool include = false,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addWhereClause(
        IdWhereClause.greaterThan(lower: id, includeLower: include),
      );
    });
  }

  QueryBuilder<WorkoutRoutine, WorkoutRoutine, QAfterWhereClause> idLessThan(
    Id id, {
    bool include = false,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addWhereClause(
        IdWhereClause.lessThan(upper: id, includeUpper: include),
      );
    });
  }

  QueryBuilder<WorkoutRoutine, WorkoutRoutine, QAfterWhereClause> idBetween(
    Id lowerId,
    Id upperId, {
    bool includeLower = true,
    bool includeUpper = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addWhereClause(
        IdWhereClause.between(
          lower: lowerId,
          includeLower: includeLower,
          upper: upperId,
          includeUpper: includeUpper,
        ),
      );
    });
  }
}

extension WorkoutRoutineQueryFilter
    on QueryBuilder<WorkoutRoutine, WorkoutRoutine, QFilterCondition> {
  QueryBuilder<WorkoutRoutine, WorkoutRoutine, QAfterFilterCondition>
  createdAtEqualTo(DateTime value) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.equalTo(property: r'createdAt', value: value),
      );
    });
  }

  QueryBuilder<WorkoutRoutine, WorkoutRoutine, QAfterFilterCondition>
  createdAtGreaterThan(DateTime value, {bool include = false}) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.greaterThan(
          include: include,
          property: r'createdAt',
          value: value,
        ),
      );
    });
  }

  QueryBuilder<WorkoutRoutine, WorkoutRoutine, QAfterFilterCondition>
  createdAtLessThan(DateTime value, {bool include = false}) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.lessThan(
          include: include,
          property: r'createdAt',
          value: value,
        ),
      );
    });
  }

  QueryBuilder<WorkoutRoutine, WorkoutRoutine, QAfterFilterCondition>
  createdAtBetween(
    DateTime lower,
    DateTime upper, {
    bool includeLower = true,
    bool includeUpper = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.between(
          property: r'createdAt',
          lower: lower,
          includeLower: includeLower,
          upper: upper,
          includeUpper: includeUpper,
        ),
      );
    });
  }

  QueryBuilder<WorkoutRoutine, WorkoutRoutine, QAfterFilterCondition>
  exercisesJsonElementEqualTo(String value, {bool caseSensitive = true}) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.equalTo(
          property: r'exercisesJson',
          value: value,
          caseSensitive: caseSensitive,
        ),
      );
    });
  }

  QueryBuilder<WorkoutRoutine, WorkoutRoutine, QAfterFilterCondition>
  exercisesJsonElementGreaterThan(
    String value, {
    bool include = false,
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.greaterThan(
          include: include,
          property: r'exercisesJson',
          value: value,
          caseSensitive: caseSensitive,
        ),
      );
    });
  }

  QueryBuilder<WorkoutRoutine, WorkoutRoutine, QAfterFilterCondition>
  exercisesJsonElementLessThan(
    String value, {
    bool include = false,
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.lessThan(
          include: include,
          property: r'exercisesJson',
          value: value,
          caseSensitive: caseSensitive,
        ),
      );
    });
  }

  QueryBuilder<WorkoutRoutine, WorkoutRoutine, QAfterFilterCondition>
  exercisesJsonElementBetween(
    String lower,
    String upper, {
    bool includeLower = true,
    bool includeUpper = true,
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.between(
          property: r'exercisesJson',
          lower: lower,
          includeLower: includeLower,
          upper: upper,
          includeUpper: includeUpper,
          caseSensitive: caseSensitive,
        ),
      );
    });
  }

  QueryBuilder<WorkoutRoutine, WorkoutRoutine, QAfterFilterCondition>
  exercisesJsonElementStartsWith(String value, {bool caseSensitive = true}) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.startsWith(
          property: r'exercisesJson',
          value: value,
          caseSensitive: caseSensitive,
        ),
      );
    });
  }

  QueryBuilder<WorkoutRoutine, WorkoutRoutine, QAfterFilterCondition>
  exercisesJsonElementEndsWith(String value, {bool caseSensitive = true}) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.endsWith(
          property: r'exercisesJson',
          value: value,
          caseSensitive: caseSensitive,
        ),
      );
    });
  }

  QueryBuilder<WorkoutRoutine, WorkoutRoutine, QAfterFilterCondition>
  exercisesJsonElementContains(String value, {bool caseSensitive = true}) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.contains(
          property: r'exercisesJson',
          value: value,
          caseSensitive: caseSensitive,
        ),
      );
    });
  }

  QueryBuilder<WorkoutRoutine, WorkoutRoutine, QAfterFilterCondition>
  exercisesJsonElementMatches(String pattern, {bool caseSensitive = true}) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.matches(
          property: r'exercisesJson',
          wildcard: pattern,
          caseSensitive: caseSensitive,
        ),
      );
    });
  }

  QueryBuilder<WorkoutRoutine, WorkoutRoutine, QAfterFilterCondition>
  exercisesJsonElementIsEmpty() {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.equalTo(property: r'exercisesJson', value: ''),
      );
    });
  }

  QueryBuilder<WorkoutRoutine, WorkoutRoutine, QAfterFilterCondition>
  exercisesJsonElementIsNotEmpty() {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.greaterThan(property: r'exercisesJson', value: ''),
      );
    });
  }

  QueryBuilder<WorkoutRoutine, WorkoutRoutine, QAfterFilterCondition>
  exercisesJsonLengthEqualTo(int length) {
    return QueryBuilder.apply(this, (query) {
      return query.listLength(r'exercisesJson', length, true, length, true);
    });
  }

  QueryBuilder<WorkoutRoutine, WorkoutRoutine, QAfterFilterCondition>
  exercisesJsonIsEmpty() {
    return QueryBuilder.apply(this, (query) {
      return query.listLength(r'exercisesJson', 0, true, 0, true);
    });
  }

  QueryBuilder<WorkoutRoutine, WorkoutRoutine, QAfterFilterCondition>
  exercisesJsonIsNotEmpty() {
    return QueryBuilder.apply(this, (query) {
      return query.listLength(r'exercisesJson', 0, false, 999999, true);
    });
  }

  QueryBuilder<WorkoutRoutine, WorkoutRoutine, QAfterFilterCondition>
  exercisesJsonLengthLessThan(int length, {bool include = false}) {
    return QueryBuilder.apply(this, (query) {
      return query.listLength(r'exercisesJson', 0, true, length, include);
    });
  }

  QueryBuilder<WorkoutRoutine, WorkoutRoutine, QAfterFilterCondition>
  exercisesJsonLengthGreaterThan(int length, {bool include = false}) {
    return QueryBuilder.apply(this, (query) {
      return query.listLength(r'exercisesJson', length, include, 999999, true);
    });
  }

  QueryBuilder<WorkoutRoutine, WorkoutRoutine, QAfterFilterCondition>
  exercisesJsonLengthBetween(
    int lower,
    int upper, {
    bool includeLower = true,
    bool includeUpper = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.listLength(
        r'exercisesJson',
        lower,
        includeLower,
        upper,
        includeUpper,
      );
    });
  }

  QueryBuilder<WorkoutRoutine, WorkoutRoutine, QAfterFilterCondition> idEqualTo(
    Id value,
  ) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.equalTo(property: r'id', value: value),
      );
    });
  }

  QueryBuilder<WorkoutRoutine, WorkoutRoutine, QAfterFilterCondition>
  idGreaterThan(Id value, {bool include = false}) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.greaterThan(
          include: include,
          property: r'id',
          value: value,
        ),
      );
    });
  }

  QueryBuilder<WorkoutRoutine, WorkoutRoutine, QAfterFilterCondition>
  idLessThan(Id value, {bool include = false}) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.lessThan(
          include: include,
          property: r'id',
          value: value,
        ),
      );
    });
  }

  QueryBuilder<WorkoutRoutine, WorkoutRoutine, QAfterFilterCondition> idBetween(
    Id lower,
    Id upper, {
    bool includeLower = true,
    bool includeUpper = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.between(
          property: r'id',
          lower: lower,
          includeLower: includeLower,
          upper: upper,
          includeUpper: includeUpper,
        ),
      );
    });
  }

  QueryBuilder<WorkoutRoutine, WorkoutRoutine, QAfterFilterCondition>
  nameEqualTo(String value, {bool caseSensitive = true}) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.equalTo(
          property: r'name',
          value: value,
          caseSensitive: caseSensitive,
        ),
      );
    });
  }

  QueryBuilder<WorkoutRoutine, WorkoutRoutine, QAfterFilterCondition>
  nameGreaterThan(
    String value, {
    bool include = false,
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.greaterThan(
          include: include,
          property: r'name',
          value: value,
          caseSensitive: caseSensitive,
        ),
      );
    });
  }

  QueryBuilder<WorkoutRoutine, WorkoutRoutine, QAfterFilterCondition>
  nameLessThan(
    String value, {
    bool include = false,
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.lessThan(
          include: include,
          property: r'name',
          value: value,
          caseSensitive: caseSensitive,
        ),
      );
    });
  }

  QueryBuilder<WorkoutRoutine, WorkoutRoutine, QAfterFilterCondition>
  nameBetween(
    String lower,
    String upper, {
    bool includeLower = true,
    bool includeUpper = true,
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.between(
          property: r'name',
          lower: lower,
          includeLower: includeLower,
          upper: upper,
          includeUpper: includeUpper,
          caseSensitive: caseSensitive,
        ),
      );
    });
  }

  QueryBuilder<WorkoutRoutine, WorkoutRoutine, QAfterFilterCondition>
  nameStartsWith(String value, {bool caseSensitive = true}) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.startsWith(
          property: r'name',
          value: value,
          caseSensitive: caseSensitive,
        ),
      );
    });
  }

  QueryBuilder<WorkoutRoutine, WorkoutRoutine, QAfterFilterCondition>
  nameEndsWith(String value, {bool caseSensitive = true}) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.endsWith(
          property: r'name',
          value: value,
          caseSensitive: caseSensitive,
        ),
      );
    });
  }

  QueryBuilder<WorkoutRoutine, WorkoutRoutine, QAfterFilterCondition>
  nameContains(String value, {bool caseSensitive = true}) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.contains(
          property: r'name',
          value: value,
          caseSensitive: caseSensitive,
        ),
      );
    });
  }

  QueryBuilder<WorkoutRoutine, WorkoutRoutine, QAfterFilterCondition>
  nameMatches(String pattern, {bool caseSensitive = true}) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.matches(
          property: r'name',
          wildcard: pattern,
          caseSensitive: caseSensitive,
        ),
      );
    });
  }

  QueryBuilder<WorkoutRoutine, WorkoutRoutine, QAfterFilterCondition>
  nameIsEmpty() {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.equalTo(property: r'name', value: ''),
      );
    });
  }

  QueryBuilder<WorkoutRoutine, WorkoutRoutine, QAfterFilterCondition>
  nameIsNotEmpty() {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.greaterThan(property: r'name', value: ''),
      );
    });
  }

  QueryBuilder<WorkoutRoutine, WorkoutRoutine, QAfterFilterCondition>
  splitTypeEqualTo(String value, {bool caseSensitive = true}) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.equalTo(
          property: r'splitType',
          value: value,
          caseSensitive: caseSensitive,
        ),
      );
    });
  }

  QueryBuilder<WorkoutRoutine, WorkoutRoutine, QAfterFilterCondition>
  splitTypeGreaterThan(
    String value, {
    bool include = false,
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.greaterThan(
          include: include,
          property: r'splitType',
          value: value,
          caseSensitive: caseSensitive,
        ),
      );
    });
  }

  QueryBuilder<WorkoutRoutine, WorkoutRoutine, QAfterFilterCondition>
  splitTypeLessThan(
    String value, {
    bool include = false,
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.lessThan(
          include: include,
          property: r'splitType',
          value: value,
          caseSensitive: caseSensitive,
        ),
      );
    });
  }

  QueryBuilder<WorkoutRoutine, WorkoutRoutine, QAfterFilterCondition>
  splitTypeBetween(
    String lower,
    String upper, {
    bool includeLower = true,
    bool includeUpper = true,
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.between(
          property: r'splitType',
          lower: lower,
          includeLower: includeLower,
          upper: upper,
          includeUpper: includeUpper,
          caseSensitive: caseSensitive,
        ),
      );
    });
  }

  QueryBuilder<WorkoutRoutine, WorkoutRoutine, QAfterFilterCondition>
  splitTypeStartsWith(String value, {bool caseSensitive = true}) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.startsWith(
          property: r'splitType',
          value: value,
          caseSensitive: caseSensitive,
        ),
      );
    });
  }

  QueryBuilder<WorkoutRoutine, WorkoutRoutine, QAfterFilterCondition>
  splitTypeEndsWith(String value, {bool caseSensitive = true}) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.endsWith(
          property: r'splitType',
          value: value,
          caseSensitive: caseSensitive,
        ),
      );
    });
  }

  QueryBuilder<WorkoutRoutine, WorkoutRoutine, QAfterFilterCondition>
  splitTypeContains(String value, {bool caseSensitive = true}) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.contains(
          property: r'splitType',
          value: value,
          caseSensitive: caseSensitive,
        ),
      );
    });
  }

  QueryBuilder<WorkoutRoutine, WorkoutRoutine, QAfterFilterCondition>
  splitTypeMatches(String pattern, {bool caseSensitive = true}) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.matches(
          property: r'splitType',
          wildcard: pattern,
          caseSensitive: caseSensitive,
        ),
      );
    });
  }

  QueryBuilder<WorkoutRoutine, WorkoutRoutine, QAfterFilterCondition>
  splitTypeIsEmpty() {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.equalTo(property: r'splitType', value: ''),
      );
    });
  }

  QueryBuilder<WorkoutRoutine, WorkoutRoutine, QAfterFilterCondition>
  splitTypeIsNotEmpty() {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.greaterThan(property: r'splitType', value: ''),
      );
    });
  }
}

extension WorkoutRoutineQueryObject
    on QueryBuilder<WorkoutRoutine, WorkoutRoutine, QFilterCondition> {}

extension WorkoutRoutineQueryLinks
    on QueryBuilder<WorkoutRoutine, WorkoutRoutine, QFilterCondition> {}

extension WorkoutRoutineQuerySortBy
    on QueryBuilder<WorkoutRoutine, WorkoutRoutine, QSortBy> {
  QueryBuilder<WorkoutRoutine, WorkoutRoutine, QAfterSortBy> sortByCreatedAt() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'createdAt', Sort.asc);
    });
  }

  QueryBuilder<WorkoutRoutine, WorkoutRoutine, QAfterSortBy>
  sortByCreatedAtDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'createdAt', Sort.desc);
    });
  }

  QueryBuilder<WorkoutRoutine, WorkoutRoutine, QAfterSortBy> sortByName() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'name', Sort.asc);
    });
  }

  QueryBuilder<WorkoutRoutine, WorkoutRoutine, QAfterSortBy> sortByNameDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'name', Sort.desc);
    });
  }

  QueryBuilder<WorkoutRoutine, WorkoutRoutine, QAfterSortBy> sortBySplitType() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'splitType', Sort.asc);
    });
  }

  QueryBuilder<WorkoutRoutine, WorkoutRoutine, QAfterSortBy>
  sortBySplitTypeDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'splitType', Sort.desc);
    });
  }
}

extension WorkoutRoutineQuerySortThenBy
    on QueryBuilder<WorkoutRoutine, WorkoutRoutine, QSortThenBy> {
  QueryBuilder<WorkoutRoutine, WorkoutRoutine, QAfterSortBy> thenByCreatedAt() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'createdAt', Sort.asc);
    });
  }

  QueryBuilder<WorkoutRoutine, WorkoutRoutine, QAfterSortBy>
  thenByCreatedAtDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'createdAt', Sort.desc);
    });
  }

  QueryBuilder<WorkoutRoutine, WorkoutRoutine, QAfterSortBy> thenById() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'id', Sort.asc);
    });
  }

  QueryBuilder<WorkoutRoutine, WorkoutRoutine, QAfterSortBy> thenByIdDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'id', Sort.desc);
    });
  }

  QueryBuilder<WorkoutRoutine, WorkoutRoutine, QAfterSortBy> thenByName() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'name', Sort.asc);
    });
  }

  QueryBuilder<WorkoutRoutine, WorkoutRoutine, QAfterSortBy> thenByNameDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'name', Sort.desc);
    });
  }

  QueryBuilder<WorkoutRoutine, WorkoutRoutine, QAfterSortBy> thenBySplitType() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'splitType', Sort.asc);
    });
  }

  QueryBuilder<WorkoutRoutine, WorkoutRoutine, QAfterSortBy>
  thenBySplitTypeDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'splitType', Sort.desc);
    });
  }
}

extension WorkoutRoutineQueryWhereDistinct
    on QueryBuilder<WorkoutRoutine, WorkoutRoutine, QDistinct> {
  QueryBuilder<WorkoutRoutine, WorkoutRoutine, QDistinct>
  distinctByCreatedAt() {
    return QueryBuilder.apply(this, (query) {
      return query.addDistinctBy(r'createdAt');
    });
  }

  QueryBuilder<WorkoutRoutine, WorkoutRoutine, QDistinct>
  distinctByExercisesJson() {
    return QueryBuilder.apply(this, (query) {
      return query.addDistinctBy(r'exercisesJson');
    });
  }

  QueryBuilder<WorkoutRoutine, WorkoutRoutine, QDistinct> distinctByName({
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addDistinctBy(r'name', caseSensitive: caseSensitive);
    });
  }

  QueryBuilder<WorkoutRoutine, WorkoutRoutine, QDistinct> distinctBySplitType({
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addDistinctBy(r'splitType', caseSensitive: caseSensitive);
    });
  }
}

extension WorkoutRoutineQueryProperty
    on QueryBuilder<WorkoutRoutine, WorkoutRoutine, QQueryProperty> {
  QueryBuilder<WorkoutRoutine, int, QQueryOperations> idProperty() {
    return QueryBuilder.apply(this, (query) {
      return query.addPropertyName(r'id');
    });
  }

  QueryBuilder<WorkoutRoutine, DateTime, QQueryOperations> createdAtProperty() {
    return QueryBuilder.apply(this, (query) {
      return query.addPropertyName(r'createdAt');
    });
  }

  QueryBuilder<WorkoutRoutine, List<String>, QQueryOperations>
  exercisesJsonProperty() {
    return QueryBuilder.apply(this, (query) {
      return query.addPropertyName(r'exercisesJson');
    });
  }

  QueryBuilder<WorkoutRoutine, String, QQueryOperations> nameProperty() {
    return QueryBuilder.apply(this, (query) {
      return query.addPropertyName(r'name');
    });
  }

  QueryBuilder<WorkoutRoutine, String, QQueryOperations> splitTypeProperty() {
    return QueryBuilder.apply(this, (query) {
      return query.addPropertyName(r'splitType');
    });
  }
}
