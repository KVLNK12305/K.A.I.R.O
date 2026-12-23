// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'vpa_rule.dart';

// **************************************************************************
// IsarCollectionGenerator
// **************************************************************************

// coverage:ignore-file
// ignore_for_file: duplicate_ignore, non_constant_identifier_names, constant_identifier_names, invalid_use_of_protected_member, unnecessary_cast, prefer_const_constructors, lines_longer_than_80_chars, require_trailing_commas, inference_failure_on_function_invocation, unnecessary_parenthesis, unnecessary_raw_strings, unnecessary_null_checks, join_return_with_assignment, prefer_final_locals, avoid_js_rounded_ints, avoid_positional_boolean_parameters, always_specify_types, experimental_member_use

extension GetVpaRuleCollection on Isar {
  IsarCollection<VpaRule> get vpaRules => this.collection();
}

const VpaRuleSchema = CollectionSchema(
  name: r'VpaRule',
  id: -5338310433771364717,
  properties: {
    r'createdAt': PropertySchema(
      id: 0,
      name: r'createdAt',
      type: IsarType.dateTime,
    ),
    r'emoji': PropertySchema(id: 1, name: r'emoji', type: IsarType.string),
    r'hitCount': PropertySchema(id: 2, name: r'hitCount', type: IsarType.long),
    r'lastHitAt': PropertySchema(
      id: 3,
      name: r'lastHitAt',
      type: IsarType.dateTime,
    ),
    r'matchType': PropertySchema(
      id: 4,
      name: r'matchType',
      type: IsarType.byte,
      enumMap: _VpaRulematchTypeEnumValueMap,
    ),
    r'maxAmount': PropertySchema(
      id: 5,
      name: r'maxAmount',
      type: IsarType.double,
    ),
    r'minAmount': PropertySchema(
      id: 6,
      name: r'minAmount',
      type: IsarType.double,
    ),
    r'pattern': PropertySchema(id: 7, name: r'pattern', type: IsarType.string),
    r'tagId': PropertySchema(id: 8, name: r'tagId', type: IsarType.string),
    r'timeWindow': PropertySchema(
      id: 9,
      name: r'timeWindow',
      type: IsarType.string,
    ),
  },

  estimateSize: _vpaRuleEstimateSize,
  serialize: _vpaRuleSerialize,
  deserialize: _vpaRuleDeserialize,
  deserializeProp: _vpaRuleDeserializeProp,
  idName: r'id',
  indexes: {
    r'pattern': IndexSchema(
      id: 7754415363613759321,
      name: r'pattern',
      unique: false,
      replace: false,
      properties: [
        IndexPropertySchema(
          name: r'pattern',
          type: IndexType.hash,
          caseSensitive: true,
        ),
      ],
    ),
  },
  links: {},
  embeddedSchemas: {},

  getId: _vpaRuleGetId,
  getLinks: _vpaRuleGetLinks,
  attach: _vpaRuleAttach,
  version: '3.4.1',
);

int _vpaRuleEstimateSize(
  VpaRule object,
  List<int> offsets,
  Map<Type, List<int>> allOffsets,
) {
  var bytesCount = offsets.last;
  bytesCount += 3 + object.emoji.length * 3;
  bytesCount += 3 + object.pattern.length * 3;
  bytesCount += 3 + object.tagId.length * 3;
  {
    final value = object.timeWindow;
    if (value != null) {
      bytesCount += 3 + value.length * 3;
    }
  }
  return bytesCount;
}

void _vpaRuleSerialize(
  VpaRule object,
  IsarWriter writer,
  List<int> offsets,
  Map<Type, List<int>> allOffsets,
) {
  writer.writeDateTime(offsets[0], object.createdAt);
  writer.writeString(offsets[1], object.emoji);
  writer.writeLong(offsets[2], object.hitCount);
  writer.writeDateTime(offsets[3], object.lastHitAt);
  writer.writeByte(offsets[4], object.matchType.index);
  writer.writeDouble(offsets[5], object.maxAmount);
  writer.writeDouble(offsets[6], object.minAmount);
  writer.writeString(offsets[7], object.pattern);
  writer.writeString(offsets[8], object.tagId);
  writer.writeString(offsets[9], object.timeWindow);
}

VpaRule _vpaRuleDeserialize(
  Id id,
  IsarReader reader,
  List<int> offsets,
  Map<Type, List<int>> allOffsets,
) {
  final object = VpaRule();
  object.createdAt = reader.readDateTime(offsets[0]);
  object.emoji = reader.readString(offsets[1]);
  object.hitCount = reader.readLong(offsets[2]);
  object.id = id;
  object.lastHitAt = reader.readDateTimeOrNull(offsets[3]);
  object.matchType =
      _VpaRulematchTypeValueEnumMap[reader.readByteOrNull(offsets[4])] ??
      VpaRuleMatchType.exactVpa;
  object.maxAmount = reader.readDoubleOrNull(offsets[5]);
  object.minAmount = reader.readDoubleOrNull(offsets[6]);
  object.pattern = reader.readString(offsets[7]);
  object.tagId = reader.readString(offsets[8]);
  object.timeWindow = reader.readStringOrNull(offsets[9]);
  return object;
}

P _vpaRuleDeserializeProp<P>(
  IsarReader reader,
  int propertyId,
  int offset,
  Map<Type, List<int>> allOffsets,
) {
  switch (propertyId) {
    case 0:
      return (reader.readDateTime(offset)) as P;
    case 1:
      return (reader.readString(offset)) as P;
    case 2:
      return (reader.readLong(offset)) as P;
    case 3:
      return (reader.readDateTimeOrNull(offset)) as P;
    case 4:
      return (_VpaRulematchTypeValueEnumMap[reader.readByteOrNull(offset)] ??
              VpaRuleMatchType.exactVpa)
          as P;
    case 5:
      return (reader.readDoubleOrNull(offset)) as P;
    case 6:
      return (reader.readDoubleOrNull(offset)) as P;
    case 7:
      return (reader.readString(offset)) as P;
    case 8:
      return (reader.readString(offset)) as P;
    case 9:
      return (reader.readStringOrNull(offset)) as P;
    default:
      throw IsarError('Unknown property with id $propertyId');
  }
}

const _VpaRulematchTypeEnumValueMap = {'exactVpa': 0, 'keyword': 1};
const _VpaRulematchTypeValueEnumMap = {
  0: VpaRuleMatchType.exactVpa,
  1: VpaRuleMatchType.keyword,
};

Id _vpaRuleGetId(VpaRule object) {
  return object.id;
}

List<IsarLinkBase<dynamic>> _vpaRuleGetLinks(VpaRule object) {
  return [];
}

void _vpaRuleAttach(IsarCollection<dynamic> col, Id id, VpaRule object) {
  object.id = id;
}

extension VpaRuleQueryWhereSort on QueryBuilder<VpaRule, VpaRule, QWhere> {
  QueryBuilder<VpaRule, VpaRule, QAfterWhere> anyId() {
    return QueryBuilder.apply(this, (query) {
      return query.addWhereClause(const IdWhereClause.any());
    });
  }
}

extension VpaRuleQueryWhere on QueryBuilder<VpaRule, VpaRule, QWhereClause> {
  QueryBuilder<VpaRule, VpaRule, QAfterWhereClause> idEqualTo(Id id) {
    return QueryBuilder.apply(this, (query) {
      return query.addWhereClause(IdWhereClause.between(lower: id, upper: id));
    });
  }

  QueryBuilder<VpaRule, VpaRule, QAfterWhereClause> idNotEqualTo(Id id) {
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

  QueryBuilder<VpaRule, VpaRule, QAfterWhereClause> idGreaterThan(
    Id id, {
    bool include = false,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addWhereClause(
        IdWhereClause.greaterThan(lower: id, includeLower: include),
      );
    });
  }

  QueryBuilder<VpaRule, VpaRule, QAfterWhereClause> idLessThan(
    Id id, {
    bool include = false,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addWhereClause(
        IdWhereClause.lessThan(upper: id, includeUpper: include),
      );
    });
  }

  QueryBuilder<VpaRule, VpaRule, QAfterWhereClause> idBetween(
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

  QueryBuilder<VpaRule, VpaRule, QAfterWhereClause> patternEqualTo(
    String pattern,
  ) {
    return QueryBuilder.apply(this, (query) {
      return query.addWhereClause(
        IndexWhereClause.equalTo(indexName: r'pattern', value: [pattern]),
      );
    });
  }

  QueryBuilder<VpaRule, VpaRule, QAfterWhereClause> patternNotEqualTo(
    String pattern,
  ) {
    return QueryBuilder.apply(this, (query) {
      if (query.whereSort == Sort.asc) {
        return query
            .addWhereClause(
              IndexWhereClause.between(
                indexName: r'pattern',
                lower: [],
                upper: [pattern],
                includeUpper: false,
              ),
            )
            .addWhereClause(
              IndexWhereClause.between(
                indexName: r'pattern',
                lower: [pattern],
                includeLower: false,
                upper: [],
              ),
            );
      } else {
        return query
            .addWhereClause(
              IndexWhereClause.between(
                indexName: r'pattern',
                lower: [pattern],
                includeLower: false,
                upper: [],
              ),
            )
            .addWhereClause(
              IndexWhereClause.between(
                indexName: r'pattern',
                lower: [],
                upper: [pattern],
                includeUpper: false,
              ),
            );
      }
    });
  }
}

extension VpaRuleQueryFilter
    on QueryBuilder<VpaRule, VpaRule, QFilterCondition> {
  QueryBuilder<VpaRule, VpaRule, QAfterFilterCondition> createdAtEqualTo(
    DateTime value,
  ) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.equalTo(property: r'createdAt', value: value),
      );
    });
  }

  QueryBuilder<VpaRule, VpaRule, QAfterFilterCondition> createdAtGreaterThan(
    DateTime value, {
    bool include = false,
  }) {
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

  QueryBuilder<VpaRule, VpaRule, QAfterFilterCondition> createdAtLessThan(
    DateTime value, {
    bool include = false,
  }) {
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

  QueryBuilder<VpaRule, VpaRule, QAfterFilterCondition> createdAtBetween(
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

  QueryBuilder<VpaRule, VpaRule, QAfterFilterCondition> emojiEqualTo(
    String value, {
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.equalTo(
          property: r'emoji',
          value: value,
          caseSensitive: caseSensitive,
        ),
      );
    });
  }

  QueryBuilder<VpaRule, VpaRule, QAfterFilterCondition> emojiGreaterThan(
    String value, {
    bool include = false,
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.greaterThan(
          include: include,
          property: r'emoji',
          value: value,
          caseSensitive: caseSensitive,
        ),
      );
    });
  }

  QueryBuilder<VpaRule, VpaRule, QAfterFilterCondition> emojiLessThan(
    String value, {
    bool include = false,
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.lessThan(
          include: include,
          property: r'emoji',
          value: value,
          caseSensitive: caseSensitive,
        ),
      );
    });
  }

  QueryBuilder<VpaRule, VpaRule, QAfterFilterCondition> emojiBetween(
    String lower,
    String upper, {
    bool includeLower = true,
    bool includeUpper = true,
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.between(
          property: r'emoji',
          lower: lower,
          includeLower: includeLower,
          upper: upper,
          includeUpper: includeUpper,
          caseSensitive: caseSensitive,
        ),
      );
    });
  }

  QueryBuilder<VpaRule, VpaRule, QAfterFilterCondition> emojiStartsWith(
    String value, {
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.startsWith(
          property: r'emoji',
          value: value,
          caseSensitive: caseSensitive,
        ),
      );
    });
  }

  QueryBuilder<VpaRule, VpaRule, QAfterFilterCondition> emojiEndsWith(
    String value, {
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.endsWith(
          property: r'emoji',
          value: value,
          caseSensitive: caseSensitive,
        ),
      );
    });
  }

  QueryBuilder<VpaRule, VpaRule, QAfterFilterCondition> emojiContains(
    String value, {
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.contains(
          property: r'emoji',
          value: value,
          caseSensitive: caseSensitive,
        ),
      );
    });
  }

  QueryBuilder<VpaRule, VpaRule, QAfterFilterCondition> emojiMatches(
    String pattern, {
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.matches(
          property: r'emoji',
          wildcard: pattern,
          caseSensitive: caseSensitive,
        ),
      );
    });
  }

  QueryBuilder<VpaRule, VpaRule, QAfterFilterCondition> emojiIsEmpty() {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.equalTo(property: r'emoji', value: ''),
      );
    });
  }

  QueryBuilder<VpaRule, VpaRule, QAfterFilterCondition> emojiIsNotEmpty() {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.greaterThan(property: r'emoji', value: ''),
      );
    });
  }

  QueryBuilder<VpaRule, VpaRule, QAfterFilterCondition> hitCountEqualTo(
    int value,
  ) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.equalTo(property: r'hitCount', value: value),
      );
    });
  }

  QueryBuilder<VpaRule, VpaRule, QAfterFilterCondition> hitCountGreaterThan(
    int value, {
    bool include = false,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.greaterThan(
          include: include,
          property: r'hitCount',
          value: value,
        ),
      );
    });
  }

  QueryBuilder<VpaRule, VpaRule, QAfterFilterCondition> hitCountLessThan(
    int value, {
    bool include = false,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.lessThan(
          include: include,
          property: r'hitCount',
          value: value,
        ),
      );
    });
  }

  QueryBuilder<VpaRule, VpaRule, QAfterFilterCondition> hitCountBetween(
    int lower,
    int upper, {
    bool includeLower = true,
    bool includeUpper = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.between(
          property: r'hitCount',
          lower: lower,
          includeLower: includeLower,
          upper: upper,
          includeUpper: includeUpper,
        ),
      );
    });
  }

  QueryBuilder<VpaRule, VpaRule, QAfterFilterCondition> idEqualTo(Id value) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.equalTo(property: r'id', value: value),
      );
    });
  }

  QueryBuilder<VpaRule, VpaRule, QAfterFilterCondition> idGreaterThan(
    Id value, {
    bool include = false,
  }) {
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

  QueryBuilder<VpaRule, VpaRule, QAfterFilterCondition> idLessThan(
    Id value, {
    bool include = false,
  }) {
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

  QueryBuilder<VpaRule, VpaRule, QAfterFilterCondition> idBetween(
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

  QueryBuilder<VpaRule, VpaRule, QAfterFilterCondition> lastHitAtIsNull() {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        const FilterCondition.isNull(property: r'lastHitAt'),
      );
    });
  }

  QueryBuilder<VpaRule, VpaRule, QAfterFilterCondition> lastHitAtIsNotNull() {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        const FilterCondition.isNotNull(property: r'lastHitAt'),
      );
    });
  }

  QueryBuilder<VpaRule, VpaRule, QAfterFilterCondition> lastHitAtEqualTo(
    DateTime? value,
  ) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.equalTo(property: r'lastHitAt', value: value),
      );
    });
  }

  QueryBuilder<VpaRule, VpaRule, QAfterFilterCondition> lastHitAtGreaterThan(
    DateTime? value, {
    bool include = false,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.greaterThan(
          include: include,
          property: r'lastHitAt',
          value: value,
        ),
      );
    });
  }

  QueryBuilder<VpaRule, VpaRule, QAfterFilterCondition> lastHitAtLessThan(
    DateTime? value, {
    bool include = false,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.lessThan(
          include: include,
          property: r'lastHitAt',
          value: value,
        ),
      );
    });
  }

  QueryBuilder<VpaRule, VpaRule, QAfterFilterCondition> lastHitAtBetween(
    DateTime? lower,
    DateTime? upper, {
    bool includeLower = true,
    bool includeUpper = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.between(
          property: r'lastHitAt',
          lower: lower,
          includeLower: includeLower,
          upper: upper,
          includeUpper: includeUpper,
        ),
      );
    });
  }

  QueryBuilder<VpaRule, VpaRule, QAfterFilterCondition> matchTypeEqualTo(
    VpaRuleMatchType value,
  ) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.equalTo(property: r'matchType', value: value),
      );
    });
  }

  QueryBuilder<VpaRule, VpaRule, QAfterFilterCondition> matchTypeGreaterThan(
    VpaRuleMatchType value, {
    bool include = false,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.greaterThan(
          include: include,
          property: r'matchType',
          value: value,
        ),
      );
    });
  }

  QueryBuilder<VpaRule, VpaRule, QAfterFilterCondition> matchTypeLessThan(
    VpaRuleMatchType value, {
    bool include = false,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.lessThan(
          include: include,
          property: r'matchType',
          value: value,
        ),
      );
    });
  }

  QueryBuilder<VpaRule, VpaRule, QAfterFilterCondition> matchTypeBetween(
    VpaRuleMatchType lower,
    VpaRuleMatchType upper, {
    bool includeLower = true,
    bool includeUpper = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.between(
          property: r'matchType',
          lower: lower,
          includeLower: includeLower,
          upper: upper,
          includeUpper: includeUpper,
        ),
      );
    });
  }

  QueryBuilder<VpaRule, VpaRule, QAfterFilterCondition> maxAmountIsNull() {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        const FilterCondition.isNull(property: r'maxAmount'),
      );
    });
  }

  QueryBuilder<VpaRule, VpaRule, QAfterFilterCondition> maxAmountIsNotNull() {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        const FilterCondition.isNotNull(property: r'maxAmount'),
      );
    });
  }

  QueryBuilder<VpaRule, VpaRule, QAfterFilterCondition> maxAmountEqualTo(
    double? value, {
    double epsilon = Query.epsilon,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.equalTo(
          property: r'maxAmount',
          value: value,

          epsilon: epsilon,
        ),
      );
    });
  }

  QueryBuilder<VpaRule, VpaRule, QAfterFilterCondition> maxAmountGreaterThan(
    double? value, {
    bool include = false,
    double epsilon = Query.epsilon,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.greaterThan(
          include: include,
          property: r'maxAmount',
          value: value,

          epsilon: epsilon,
        ),
      );
    });
  }

  QueryBuilder<VpaRule, VpaRule, QAfterFilterCondition> maxAmountLessThan(
    double? value, {
    bool include = false,
    double epsilon = Query.epsilon,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.lessThan(
          include: include,
          property: r'maxAmount',
          value: value,

          epsilon: epsilon,
        ),
      );
    });
  }

  QueryBuilder<VpaRule, VpaRule, QAfterFilterCondition> maxAmountBetween(
    double? lower,
    double? upper, {
    bool includeLower = true,
    bool includeUpper = true,
    double epsilon = Query.epsilon,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.between(
          property: r'maxAmount',
          lower: lower,
          includeLower: includeLower,
          upper: upper,
          includeUpper: includeUpper,

          epsilon: epsilon,
        ),
      );
    });
  }

  QueryBuilder<VpaRule, VpaRule, QAfterFilterCondition> minAmountIsNull() {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        const FilterCondition.isNull(property: r'minAmount'),
      );
    });
  }

  QueryBuilder<VpaRule, VpaRule, QAfterFilterCondition> minAmountIsNotNull() {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        const FilterCondition.isNotNull(property: r'minAmount'),
      );
    });
  }

  QueryBuilder<VpaRule, VpaRule, QAfterFilterCondition> minAmountEqualTo(
    double? value, {
    double epsilon = Query.epsilon,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.equalTo(
          property: r'minAmount',
          value: value,

          epsilon: epsilon,
        ),
      );
    });
  }

  QueryBuilder<VpaRule, VpaRule, QAfterFilterCondition> minAmountGreaterThan(
    double? value, {
    bool include = false,
    double epsilon = Query.epsilon,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.greaterThan(
          include: include,
          property: r'minAmount',
          value: value,

          epsilon: epsilon,
        ),
      );
    });
  }

  QueryBuilder<VpaRule, VpaRule, QAfterFilterCondition> minAmountLessThan(
    double? value, {
    bool include = false,
    double epsilon = Query.epsilon,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.lessThan(
          include: include,
          property: r'minAmount',
          value: value,

          epsilon: epsilon,
        ),
      );
    });
  }

  QueryBuilder<VpaRule, VpaRule, QAfterFilterCondition> minAmountBetween(
    double? lower,
    double? upper, {
    bool includeLower = true,
    bool includeUpper = true,
    double epsilon = Query.epsilon,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.between(
          property: r'minAmount',
          lower: lower,
          includeLower: includeLower,
          upper: upper,
          includeUpper: includeUpper,

          epsilon: epsilon,
        ),
      );
    });
  }

  QueryBuilder<VpaRule, VpaRule, QAfterFilterCondition> patternEqualTo(
    String value, {
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.equalTo(
          property: r'pattern',
          value: value,
          caseSensitive: caseSensitive,
        ),
      );
    });
  }

  QueryBuilder<VpaRule, VpaRule, QAfterFilterCondition> patternGreaterThan(
    String value, {
    bool include = false,
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.greaterThan(
          include: include,
          property: r'pattern',
          value: value,
          caseSensitive: caseSensitive,
        ),
      );
    });
  }

  QueryBuilder<VpaRule, VpaRule, QAfterFilterCondition> patternLessThan(
    String value, {
    bool include = false,
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.lessThan(
          include: include,
          property: r'pattern',
          value: value,
          caseSensitive: caseSensitive,
        ),
      );
    });
  }

  QueryBuilder<VpaRule, VpaRule, QAfterFilterCondition> patternBetween(
    String lower,
    String upper, {
    bool includeLower = true,
    bool includeUpper = true,
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.between(
          property: r'pattern',
          lower: lower,
          includeLower: includeLower,
          upper: upper,
          includeUpper: includeUpper,
          caseSensitive: caseSensitive,
        ),
      );
    });
  }

  QueryBuilder<VpaRule, VpaRule, QAfterFilterCondition> patternStartsWith(
    String value, {
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.startsWith(
          property: r'pattern',
          value: value,
          caseSensitive: caseSensitive,
        ),
      );
    });
  }

  QueryBuilder<VpaRule, VpaRule, QAfterFilterCondition> patternEndsWith(
    String value, {
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.endsWith(
          property: r'pattern',
          value: value,
          caseSensitive: caseSensitive,
        ),
      );
    });
  }

  QueryBuilder<VpaRule, VpaRule, QAfterFilterCondition> patternContains(
    String value, {
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.contains(
          property: r'pattern',
          value: value,
          caseSensitive: caseSensitive,
        ),
      );
    });
  }

  QueryBuilder<VpaRule, VpaRule, QAfterFilterCondition> patternMatches(
    String pattern, {
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.matches(
          property: r'pattern',
          wildcard: pattern,
          caseSensitive: caseSensitive,
        ),
      );
    });
  }

  QueryBuilder<VpaRule, VpaRule, QAfterFilterCondition> patternIsEmpty() {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.equalTo(property: r'pattern', value: ''),
      );
    });
  }

  QueryBuilder<VpaRule, VpaRule, QAfterFilterCondition> patternIsNotEmpty() {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.greaterThan(property: r'pattern', value: ''),
      );
    });
  }

  QueryBuilder<VpaRule, VpaRule, QAfterFilterCondition> tagIdEqualTo(
    String value, {
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.equalTo(
          property: r'tagId',
          value: value,
          caseSensitive: caseSensitive,
        ),
      );
    });
  }

  QueryBuilder<VpaRule, VpaRule, QAfterFilterCondition> tagIdGreaterThan(
    String value, {
    bool include = false,
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.greaterThan(
          include: include,
          property: r'tagId',
          value: value,
          caseSensitive: caseSensitive,
        ),
      );
    });
  }

  QueryBuilder<VpaRule, VpaRule, QAfterFilterCondition> tagIdLessThan(
    String value, {
    bool include = false,
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.lessThan(
          include: include,
          property: r'tagId',
          value: value,
          caseSensitive: caseSensitive,
        ),
      );
    });
  }

  QueryBuilder<VpaRule, VpaRule, QAfterFilterCondition> tagIdBetween(
    String lower,
    String upper, {
    bool includeLower = true,
    bool includeUpper = true,
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.between(
          property: r'tagId',
          lower: lower,
          includeLower: includeLower,
          upper: upper,
          includeUpper: includeUpper,
          caseSensitive: caseSensitive,
        ),
      );
    });
  }

  QueryBuilder<VpaRule, VpaRule, QAfterFilterCondition> tagIdStartsWith(
    String value, {
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.startsWith(
          property: r'tagId',
          value: value,
          caseSensitive: caseSensitive,
        ),
      );
    });
  }

  QueryBuilder<VpaRule, VpaRule, QAfterFilterCondition> tagIdEndsWith(
    String value, {
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.endsWith(
          property: r'tagId',
          value: value,
          caseSensitive: caseSensitive,
        ),
      );
    });
  }

  QueryBuilder<VpaRule, VpaRule, QAfterFilterCondition> tagIdContains(
    String value, {
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.contains(
          property: r'tagId',
          value: value,
          caseSensitive: caseSensitive,
        ),
      );
    });
  }

  QueryBuilder<VpaRule, VpaRule, QAfterFilterCondition> tagIdMatches(
    String pattern, {
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.matches(
          property: r'tagId',
          wildcard: pattern,
          caseSensitive: caseSensitive,
        ),
      );
    });
  }

  QueryBuilder<VpaRule, VpaRule, QAfterFilterCondition> tagIdIsEmpty() {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.equalTo(property: r'tagId', value: ''),
      );
    });
  }

  QueryBuilder<VpaRule, VpaRule, QAfterFilterCondition> tagIdIsNotEmpty() {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.greaterThan(property: r'tagId', value: ''),
      );
    });
  }

  QueryBuilder<VpaRule, VpaRule, QAfterFilterCondition> timeWindowIsNull() {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        const FilterCondition.isNull(property: r'timeWindow'),
      );
    });
  }

  QueryBuilder<VpaRule, VpaRule, QAfterFilterCondition> timeWindowIsNotNull() {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        const FilterCondition.isNotNull(property: r'timeWindow'),
      );
    });
  }

  QueryBuilder<VpaRule, VpaRule, QAfterFilterCondition> timeWindowEqualTo(
    String? value, {
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.equalTo(
          property: r'timeWindow',
          value: value,
          caseSensitive: caseSensitive,
        ),
      );
    });
  }

  QueryBuilder<VpaRule, VpaRule, QAfterFilterCondition> timeWindowGreaterThan(
    String? value, {
    bool include = false,
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.greaterThan(
          include: include,
          property: r'timeWindow',
          value: value,
          caseSensitive: caseSensitive,
        ),
      );
    });
  }

  QueryBuilder<VpaRule, VpaRule, QAfterFilterCondition> timeWindowLessThan(
    String? value, {
    bool include = false,
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.lessThan(
          include: include,
          property: r'timeWindow',
          value: value,
          caseSensitive: caseSensitive,
        ),
      );
    });
  }

  QueryBuilder<VpaRule, VpaRule, QAfterFilterCondition> timeWindowBetween(
    String? lower,
    String? upper, {
    bool includeLower = true,
    bool includeUpper = true,
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.between(
          property: r'timeWindow',
          lower: lower,
          includeLower: includeLower,
          upper: upper,
          includeUpper: includeUpper,
          caseSensitive: caseSensitive,
        ),
      );
    });
  }

  QueryBuilder<VpaRule, VpaRule, QAfterFilterCondition> timeWindowStartsWith(
    String value, {
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.startsWith(
          property: r'timeWindow',
          value: value,
          caseSensitive: caseSensitive,
        ),
      );
    });
  }

  QueryBuilder<VpaRule, VpaRule, QAfterFilterCondition> timeWindowEndsWith(
    String value, {
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.endsWith(
          property: r'timeWindow',
          value: value,
          caseSensitive: caseSensitive,
        ),
      );
    });
  }

  QueryBuilder<VpaRule, VpaRule, QAfterFilterCondition> timeWindowContains(
    String value, {
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.contains(
          property: r'timeWindow',
          value: value,
          caseSensitive: caseSensitive,
        ),
      );
    });
  }

  QueryBuilder<VpaRule, VpaRule, QAfterFilterCondition> timeWindowMatches(
    String pattern, {
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.matches(
          property: r'timeWindow',
          wildcard: pattern,
          caseSensitive: caseSensitive,
        ),
      );
    });
  }

  QueryBuilder<VpaRule, VpaRule, QAfterFilterCondition> timeWindowIsEmpty() {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.equalTo(property: r'timeWindow', value: ''),
      );
    });
  }

  QueryBuilder<VpaRule, VpaRule, QAfterFilterCondition> timeWindowIsNotEmpty() {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.greaterThan(property: r'timeWindow', value: ''),
      );
    });
  }
}

extension VpaRuleQueryObject
    on QueryBuilder<VpaRule, VpaRule, QFilterCondition> {}

extension VpaRuleQueryLinks
    on QueryBuilder<VpaRule, VpaRule, QFilterCondition> {}

extension VpaRuleQuerySortBy on QueryBuilder<VpaRule, VpaRule, QSortBy> {
  QueryBuilder<VpaRule, VpaRule, QAfterSortBy> sortByCreatedAt() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'createdAt', Sort.asc);
    });
  }

  QueryBuilder<VpaRule, VpaRule, QAfterSortBy> sortByCreatedAtDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'createdAt', Sort.desc);
    });
  }

  QueryBuilder<VpaRule, VpaRule, QAfterSortBy> sortByEmoji() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'emoji', Sort.asc);
    });
  }

  QueryBuilder<VpaRule, VpaRule, QAfterSortBy> sortByEmojiDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'emoji', Sort.desc);
    });
  }

  QueryBuilder<VpaRule, VpaRule, QAfterSortBy> sortByHitCount() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'hitCount', Sort.asc);
    });
  }

  QueryBuilder<VpaRule, VpaRule, QAfterSortBy> sortByHitCountDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'hitCount', Sort.desc);
    });
  }

  QueryBuilder<VpaRule, VpaRule, QAfterSortBy> sortByLastHitAt() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'lastHitAt', Sort.asc);
    });
  }

  QueryBuilder<VpaRule, VpaRule, QAfterSortBy> sortByLastHitAtDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'lastHitAt', Sort.desc);
    });
  }

  QueryBuilder<VpaRule, VpaRule, QAfterSortBy> sortByMatchType() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'matchType', Sort.asc);
    });
  }

  QueryBuilder<VpaRule, VpaRule, QAfterSortBy> sortByMatchTypeDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'matchType', Sort.desc);
    });
  }

  QueryBuilder<VpaRule, VpaRule, QAfterSortBy> sortByMaxAmount() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'maxAmount', Sort.asc);
    });
  }

  QueryBuilder<VpaRule, VpaRule, QAfterSortBy> sortByMaxAmountDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'maxAmount', Sort.desc);
    });
  }

  QueryBuilder<VpaRule, VpaRule, QAfterSortBy> sortByMinAmount() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'minAmount', Sort.asc);
    });
  }

  QueryBuilder<VpaRule, VpaRule, QAfterSortBy> sortByMinAmountDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'minAmount', Sort.desc);
    });
  }

  QueryBuilder<VpaRule, VpaRule, QAfterSortBy> sortByPattern() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'pattern', Sort.asc);
    });
  }

  QueryBuilder<VpaRule, VpaRule, QAfterSortBy> sortByPatternDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'pattern', Sort.desc);
    });
  }

  QueryBuilder<VpaRule, VpaRule, QAfterSortBy> sortByTagId() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'tagId', Sort.asc);
    });
  }

  QueryBuilder<VpaRule, VpaRule, QAfterSortBy> sortByTagIdDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'tagId', Sort.desc);
    });
  }

  QueryBuilder<VpaRule, VpaRule, QAfterSortBy> sortByTimeWindow() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'timeWindow', Sort.asc);
    });
  }

  QueryBuilder<VpaRule, VpaRule, QAfterSortBy> sortByTimeWindowDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'timeWindow', Sort.desc);
    });
  }
}

extension VpaRuleQuerySortThenBy
    on QueryBuilder<VpaRule, VpaRule, QSortThenBy> {
  QueryBuilder<VpaRule, VpaRule, QAfterSortBy> thenByCreatedAt() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'createdAt', Sort.asc);
    });
  }

  QueryBuilder<VpaRule, VpaRule, QAfterSortBy> thenByCreatedAtDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'createdAt', Sort.desc);
    });
  }

  QueryBuilder<VpaRule, VpaRule, QAfterSortBy> thenByEmoji() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'emoji', Sort.asc);
    });
  }

  QueryBuilder<VpaRule, VpaRule, QAfterSortBy> thenByEmojiDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'emoji', Sort.desc);
    });
  }

  QueryBuilder<VpaRule, VpaRule, QAfterSortBy> thenByHitCount() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'hitCount', Sort.asc);
    });
  }

  QueryBuilder<VpaRule, VpaRule, QAfterSortBy> thenByHitCountDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'hitCount', Sort.desc);
    });
  }

  QueryBuilder<VpaRule, VpaRule, QAfterSortBy> thenById() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'id', Sort.asc);
    });
  }

  QueryBuilder<VpaRule, VpaRule, QAfterSortBy> thenByIdDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'id', Sort.desc);
    });
  }

  QueryBuilder<VpaRule, VpaRule, QAfterSortBy> thenByLastHitAt() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'lastHitAt', Sort.asc);
    });
  }

  QueryBuilder<VpaRule, VpaRule, QAfterSortBy> thenByLastHitAtDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'lastHitAt', Sort.desc);
    });
  }

  QueryBuilder<VpaRule, VpaRule, QAfterSortBy> thenByMatchType() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'matchType', Sort.asc);
    });
  }

  QueryBuilder<VpaRule, VpaRule, QAfterSortBy> thenByMatchTypeDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'matchType', Sort.desc);
    });
  }

  QueryBuilder<VpaRule, VpaRule, QAfterSortBy> thenByMaxAmount() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'maxAmount', Sort.asc);
    });
  }

  QueryBuilder<VpaRule, VpaRule, QAfterSortBy> thenByMaxAmountDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'maxAmount', Sort.desc);
    });
  }

  QueryBuilder<VpaRule, VpaRule, QAfterSortBy> thenByMinAmount() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'minAmount', Sort.asc);
    });
  }

  QueryBuilder<VpaRule, VpaRule, QAfterSortBy> thenByMinAmountDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'minAmount', Sort.desc);
    });
  }

  QueryBuilder<VpaRule, VpaRule, QAfterSortBy> thenByPattern() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'pattern', Sort.asc);
    });
  }

  QueryBuilder<VpaRule, VpaRule, QAfterSortBy> thenByPatternDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'pattern', Sort.desc);
    });
  }

  QueryBuilder<VpaRule, VpaRule, QAfterSortBy> thenByTagId() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'tagId', Sort.asc);
    });
  }

  QueryBuilder<VpaRule, VpaRule, QAfterSortBy> thenByTagIdDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'tagId', Sort.desc);
    });
  }

  QueryBuilder<VpaRule, VpaRule, QAfterSortBy> thenByTimeWindow() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'timeWindow', Sort.asc);
    });
  }

  QueryBuilder<VpaRule, VpaRule, QAfterSortBy> thenByTimeWindowDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'timeWindow', Sort.desc);
    });
  }
}

extension VpaRuleQueryWhereDistinct
    on QueryBuilder<VpaRule, VpaRule, QDistinct> {
  QueryBuilder<VpaRule, VpaRule, QDistinct> distinctByCreatedAt() {
    return QueryBuilder.apply(this, (query) {
      return query.addDistinctBy(r'createdAt');
    });
  }

  QueryBuilder<VpaRule, VpaRule, QDistinct> distinctByEmoji({
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addDistinctBy(r'emoji', caseSensitive: caseSensitive);
    });
  }

  QueryBuilder<VpaRule, VpaRule, QDistinct> distinctByHitCount() {
    return QueryBuilder.apply(this, (query) {
      return query.addDistinctBy(r'hitCount');
    });
  }

  QueryBuilder<VpaRule, VpaRule, QDistinct> distinctByLastHitAt() {
    return QueryBuilder.apply(this, (query) {
      return query.addDistinctBy(r'lastHitAt');
    });
  }

  QueryBuilder<VpaRule, VpaRule, QDistinct> distinctByMatchType() {
    return QueryBuilder.apply(this, (query) {
      return query.addDistinctBy(r'matchType');
    });
  }

  QueryBuilder<VpaRule, VpaRule, QDistinct> distinctByMaxAmount() {
    return QueryBuilder.apply(this, (query) {
      return query.addDistinctBy(r'maxAmount');
    });
  }

  QueryBuilder<VpaRule, VpaRule, QDistinct> distinctByMinAmount() {
    return QueryBuilder.apply(this, (query) {
      return query.addDistinctBy(r'minAmount');
    });
  }

  QueryBuilder<VpaRule, VpaRule, QDistinct> distinctByPattern({
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addDistinctBy(r'pattern', caseSensitive: caseSensitive);
    });
  }

  QueryBuilder<VpaRule, VpaRule, QDistinct> distinctByTagId({
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addDistinctBy(r'tagId', caseSensitive: caseSensitive);
    });
  }

  QueryBuilder<VpaRule, VpaRule, QDistinct> distinctByTimeWindow({
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addDistinctBy(r'timeWindow', caseSensitive: caseSensitive);
    });
  }
}

extension VpaRuleQueryProperty
    on QueryBuilder<VpaRule, VpaRule, QQueryProperty> {
  QueryBuilder<VpaRule, int, QQueryOperations> idProperty() {
    return QueryBuilder.apply(this, (query) {
      return query.addPropertyName(r'id');
    });
  }

  QueryBuilder<VpaRule, DateTime, QQueryOperations> createdAtProperty() {
    return QueryBuilder.apply(this, (query) {
      return query.addPropertyName(r'createdAt');
    });
  }

  QueryBuilder<VpaRule, String, QQueryOperations> emojiProperty() {
    return QueryBuilder.apply(this, (query) {
      return query.addPropertyName(r'emoji');
    });
  }

  QueryBuilder<VpaRule, int, QQueryOperations> hitCountProperty() {
    return QueryBuilder.apply(this, (query) {
      return query.addPropertyName(r'hitCount');
    });
  }

  QueryBuilder<VpaRule, DateTime?, QQueryOperations> lastHitAtProperty() {
    return QueryBuilder.apply(this, (query) {
      return query.addPropertyName(r'lastHitAt');
    });
  }

  QueryBuilder<VpaRule, VpaRuleMatchType, QQueryOperations>
  matchTypeProperty() {
    return QueryBuilder.apply(this, (query) {
      return query.addPropertyName(r'matchType');
    });
  }

  QueryBuilder<VpaRule, double?, QQueryOperations> maxAmountProperty() {
    return QueryBuilder.apply(this, (query) {
      return query.addPropertyName(r'maxAmount');
    });
  }

  QueryBuilder<VpaRule, double?, QQueryOperations> minAmountProperty() {
    return QueryBuilder.apply(this, (query) {
      return query.addPropertyName(r'minAmount');
    });
  }

  QueryBuilder<VpaRule, String, QQueryOperations> patternProperty() {
    return QueryBuilder.apply(this, (query) {
      return query.addPropertyName(r'pattern');
    });
  }

  QueryBuilder<VpaRule, String, QQueryOperations> tagIdProperty() {
    return QueryBuilder.apply(this, (query) {
      return query.addPropertyName(r'tagId');
    });
  }

  QueryBuilder<VpaRule, String?, QQueryOperations> timeWindowProperty() {
    return QueryBuilder.apply(this, (query) {
      return query.addPropertyName(r'timeWindow');
    });
  }
}
