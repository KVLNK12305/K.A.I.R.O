// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'financial_event.dart';

// **************************************************************************
// IsarCollectionGenerator
// **************************************************************************

// coverage:ignore-file
// ignore_for_file: duplicate_ignore, non_constant_identifier_names, constant_identifier_names, invalid_use_of_protected_member, unnecessary_cast, prefer_const_constructors, lines_longer_than_80_chars, require_trailing_commas, inference_failure_on_function_invocation, unnecessary_parenthesis, unnecessary_raw_strings, unnecessary_null_checks, join_return_with_assignment, prefer_final_locals, avoid_js_rounded_ints, avoid_positional_boolean_parameters, always_specify_types, experimental_member_use

extension GetFinancialEventCollection on Isar {
  IsarCollection<FinancialEvent> get financialEvents => this.collection();
}

const FinancialEventSchema = CollectionSchema(
  name: r'FinancialEvent',
  id: -8135353649938423405,
  properties: {
    r'accountLast4': PropertySchema(
      id: 0,
      name: r'accountLast4',
      type: IsarType.string,
    ),
    r'amount': PropertySchema(id: 1, name: r'amount', type: IsarType.double),
    r'category': PropertySchema(
      id: 2,
      name: r'category',
      type: IsarType.string,
    ),
    r'confidence': PropertySchema(
      id: 3,
      name: r'confidence',
      type: IsarType.string,
    ),
    r'contactName': PropertySchema(
      id: 4,
      name: r'contactName',
      type: IsarType.string,
    ),
    r'currency': PropertySchema(
      id: 5,
      name: r'currency',
      type: IsarType.string,
    ),
    r'destinationAccountId': PropertySchema(
      id: 6,
      name: r'destinationAccountId',
      type: IsarType.long,
    ),
    r'emoji': PropertySchema(id: 7, name: r'emoji', type: IsarType.string),
    r'foreignAmount': PropertySchema(
      id: 8,
      name: r'foreignAmount',
      type: IsarType.double,
    ),
    r'foreignCurrency': PropertySchema(
      id: 9,
      name: r'foreignCurrency',
      type: IsarType.string,
    ),
    r'isRecurring': PropertySchema(
      id: 10,
      name: r'isRecurring',
      type: IsarType.bool,
    ),
    r'isSelfTransfer': PropertySchema(
      id: 11,
      name: r'isSelfTransfer',
      type: IsarType.bool,
    ),
    r'merchantOrEntity': PropertySchema(
      id: 12,
      name: r'merchantOrEntity',
      type: IsarType.string,
    ),
    r'needsReview': PropertySchema(
      id: 13,
      name: r'needsReview',
      type: IsarType.bool,
    ),
    r'notes': PropertySchema(id: 14, name: r'notes', type: IsarType.string),
    r'payeeEdited': PropertySchema(
      id: 15,
      name: r'payeeEdited',
      type: IsarType.bool,
    ),
    r'plannedPaymentId': PropertySchema(
      id: 16,
      name: r'plannedPaymentId',
      type: IsarType.long,
    ),
    r'rawHash': PropertySchema(id: 17, name: r'rawHash', type: IsarType.string),
    r'rawTransactionId': PropertySchema(
      id: 18,
      name: r'rawTransactionId',
      type: IsarType.long,
    ),
    r'referenceNumber': PropertySchema(
      id: 19,
      name: r'referenceNumber',
      type: IsarType.string,
    ),
    r'source': PropertySchema(id: 20, name: r'source', type: IsarType.string),
    r'sourceAccountId': PropertySchema(
      id: 21,
      name: r'sourceAccountId',
      type: IsarType.long,
    ),
    r'timestamp': PropertySchema(
      id: 22,
      name: r'timestamp',
      type: IsarType.dateTime,
    ),
    r'type': PropertySchema(
      id: 23,
      name: r'type',
      type: IsarType.byte,
      enumMap: _FinancialEventtypeEnumValueMap,
    ),
    r'utrRrn': PropertySchema(id: 24, name: r'utrRrn', type: IsarType.string),
    r'vpaOrMerchant': PropertySchema(
      id: 25,
      name: r'vpaOrMerchant',
      type: IsarType.string,
    ),
  },

  estimateSize: _financialEventEstimateSize,
  serialize: _financialEventSerialize,
  deserialize: _financialEventDeserialize,
  deserializeProp: _financialEventDeserializeProp,
  idName: r'id',
  indexes: {
    r'timestamp': IndexSchema(
      id: 1852253767416892198,
      name: r'timestamp',
      unique: false,
      replace: false,
      properties: [
        IndexPropertySchema(
          name: r'timestamp',
          type: IndexType.value,
          caseSensitive: false,
        ),
      ],
    ),
    r'category': IndexSchema(
      id: -7560358558326323820,
      name: r'category',
      unique: false,
      replace: false,
      properties: [
        IndexPropertySchema(
          name: r'category',
          type: IndexType.hash,
          caseSensitive: true,
        ),
      ],
    ),
    r'referenceNumber': IndexSchema(
      id: -1505394869653403563,
      name: r'referenceNumber',
      unique: false,
      replace: false,
      properties: [
        IndexPropertySchema(
          name: r'referenceNumber',
          type: IndexType.hash,
          caseSensitive: true,
        ),
      ],
    ),
    r'utrRrn': IndexSchema(
      id: 1754442553483155869,
      name: r'utrRrn',
      unique: false,
      replace: false,
      properties: [
        IndexPropertySchema(
          name: r'utrRrn',
          type: IndexType.hash,
          caseSensitive: true,
        ),
      ],
    ),
    r'accountLast4': IndexSchema(
      id: -5024326739347170158,
      name: r'accountLast4',
      unique: false,
      replace: false,
      properties: [
        IndexPropertySchema(
          name: r'accountLast4',
          type: IndexType.hash,
          caseSensitive: true,
        ),
      ],
    ),
    r'rawHash': IndexSchema(
      id: -2700101669561745490,
      name: r'rawHash',
      unique: false,
      replace: false,
      properties: [
        IndexPropertySchema(
          name: r'rawHash',
          type: IndexType.hash,
          caseSensitive: true,
        ),
      ],
    ),
  },
  links: {},
  embeddedSchemas: {},

  getId: _financialEventGetId,
  getLinks: _financialEventGetLinks,
  attach: _financialEventAttach,
  version: '3.4.1',
);

int _financialEventEstimateSize(
  FinancialEvent object,
  List<int> offsets,
  Map<Type, List<int>> allOffsets,
) {
  var bytesCount = offsets.last;
  {
    final value = object.accountLast4;
    if (value != null) {
      bytesCount += 3 + value.length * 3;
    }
  }
  bytesCount += 3 + object.category.length * 3;
  bytesCount += 3 + object.confidence.length * 3;
  {
    final value = object.contactName;
    if (value != null) {
      bytesCount += 3 + value.length * 3;
    }
  }
  bytesCount += 3 + object.currency.length * 3;
  bytesCount += 3 + object.emoji.length * 3;
  {
    final value = object.foreignCurrency;
    if (value != null) {
      bytesCount += 3 + value.length * 3;
    }
  }
  bytesCount += 3 + object.merchantOrEntity.length * 3;
  bytesCount += 3 + object.notes.length * 3;
  bytesCount += 3 + object.rawHash.length * 3;
  {
    final value = object.referenceNumber;
    if (value != null) {
      bytesCount += 3 + value.length * 3;
    }
  }
  bytesCount += 3 + object.source.length * 3;
  {
    final value = object.utrRrn;
    if (value != null) {
      bytesCount += 3 + value.length * 3;
    }
  }
  bytesCount += 3 + object.vpaOrMerchant.length * 3;
  return bytesCount;
}

void _financialEventSerialize(
  FinancialEvent object,
  IsarWriter writer,
  List<int> offsets,
  Map<Type, List<int>> allOffsets,
) {
  writer.writeString(offsets[0], object.accountLast4);
  writer.writeDouble(offsets[1], object.amount);
  writer.writeString(offsets[2], object.category);
  writer.writeString(offsets[3], object.confidence);
  writer.writeString(offsets[4], object.contactName);
  writer.writeString(offsets[5], object.currency);
  writer.writeLong(offsets[6], object.destinationAccountId);
  writer.writeString(offsets[7], object.emoji);
  writer.writeDouble(offsets[8], object.foreignAmount);
  writer.writeString(offsets[9], object.foreignCurrency);
  writer.writeBool(offsets[10], object.isRecurring);
  writer.writeBool(offsets[11], object.isSelfTransfer);
  writer.writeString(offsets[12], object.merchantOrEntity);
  writer.writeBool(offsets[13], object.needsReview);
  writer.writeString(offsets[14], object.notes);
  writer.writeBool(offsets[15], object.payeeEdited);
  writer.writeLong(offsets[16], object.plannedPaymentId);
  writer.writeString(offsets[17], object.rawHash);
  writer.writeLong(offsets[18], object.rawTransactionId);
  writer.writeString(offsets[19], object.referenceNumber);
  writer.writeString(offsets[20], object.source);
  writer.writeLong(offsets[21], object.sourceAccountId);
  writer.writeDateTime(offsets[22], object.timestamp);
  writer.writeByte(offsets[23], object.type.index);
  writer.writeString(offsets[24], object.utrRrn);
  writer.writeString(offsets[25], object.vpaOrMerchant);
}

FinancialEvent _financialEventDeserialize(
  Id id,
  IsarReader reader,
  List<int> offsets,
  Map<Type, List<int>> allOffsets,
) {
  final object = FinancialEvent();
  object.accountLast4 = reader.readStringOrNull(offsets[0]);
  object.amount = reader.readDouble(offsets[1]);
  object.category = reader.readString(offsets[2]);
  object.confidence = reader.readString(offsets[3]);
  object.contactName = reader.readStringOrNull(offsets[4]);
  object.currency = reader.readString(offsets[5]);
  object.destinationAccountId = reader.readLongOrNull(offsets[6]);
  object.emoji = reader.readString(offsets[7]);
  object.foreignAmount = reader.readDoubleOrNull(offsets[8]);
  object.foreignCurrency = reader.readStringOrNull(offsets[9]);
  object.id = id;
  object.isRecurring = reader.readBool(offsets[10]);
  object.isSelfTransfer = reader.readBool(offsets[11]);
  object.merchantOrEntity = reader.readString(offsets[12]);
  object.needsReview = reader.readBool(offsets[13]);
  object.notes = reader.readString(offsets[14]);
  object.payeeEdited = reader.readBool(offsets[15]);
  object.plannedPaymentId = reader.readLongOrNull(offsets[16]);
  object.rawHash = reader.readString(offsets[17]);
  object.rawTransactionId = reader.readLongOrNull(offsets[18]);
  object.referenceNumber = reader.readStringOrNull(offsets[19]);
  object.source = reader.readString(offsets[20]);
  object.sourceAccountId = reader.readLongOrNull(offsets[21]);
  object.timestamp = reader.readDateTime(offsets[22]);
  object.type =
      _FinancialEventtypeValueEnumMap[reader.readByteOrNull(offsets[23])] ??
      FinancialEventType.inflow;
  object.utrRrn = reader.readStringOrNull(offsets[24]);
  object.vpaOrMerchant = reader.readString(offsets[25]);
  return object;
}

P _financialEventDeserializeProp<P>(
  IsarReader reader,
  int propertyId,
  int offset,
  Map<Type, List<int>> allOffsets,
) {
  switch (propertyId) {
    case 0:
      return (reader.readStringOrNull(offset)) as P;
    case 1:
      return (reader.readDouble(offset)) as P;
    case 2:
      return (reader.readString(offset)) as P;
    case 3:
      return (reader.readString(offset)) as P;
    case 4:
      return (reader.readStringOrNull(offset)) as P;
    case 5:
      return (reader.readString(offset)) as P;
    case 6:
      return (reader.readLongOrNull(offset)) as P;
    case 7:
      return (reader.readString(offset)) as P;
    case 8:
      return (reader.readDoubleOrNull(offset)) as P;
    case 9:
      return (reader.readStringOrNull(offset)) as P;
    case 10:
      return (reader.readBool(offset)) as P;
    case 11:
      return (reader.readBool(offset)) as P;
    case 12:
      return (reader.readString(offset)) as P;
    case 13:
      return (reader.readBool(offset)) as P;
    case 14:
      return (reader.readString(offset)) as P;
    case 15:
      return (reader.readBool(offset)) as P;
    case 16:
      return (reader.readLongOrNull(offset)) as P;
    case 17:
      return (reader.readString(offset)) as P;
    case 18:
      return (reader.readLongOrNull(offset)) as P;
    case 19:
      return (reader.readStringOrNull(offset)) as P;
    case 20:
      return (reader.readString(offset)) as P;
    case 21:
      return (reader.readLongOrNull(offset)) as P;
    case 22:
      return (reader.readDateTime(offset)) as P;
    case 23:
      return (_FinancialEventtypeValueEnumMap[reader.readByteOrNull(offset)] ??
              FinancialEventType.inflow)
          as P;
    case 24:
      return (reader.readStringOrNull(offset)) as P;
    case 25:
      return (reader.readString(offset)) as P;
    default:
      throw IsarError('Unknown property with id $propertyId');
  }
}

const _FinancialEventtypeEnumValueMap = {
  'inflow': 0,
  'outflow': 1,
  'transfer': 2,
  'investment': 3,
};
const _FinancialEventtypeValueEnumMap = {
  0: FinancialEventType.inflow,
  1: FinancialEventType.outflow,
  2: FinancialEventType.transfer,
  3: FinancialEventType.investment,
};

Id _financialEventGetId(FinancialEvent object) {
  return object.id;
}

List<IsarLinkBase<dynamic>> _financialEventGetLinks(FinancialEvent object) {
  return [];
}

void _financialEventAttach(
  IsarCollection<dynamic> col,
  Id id,
  FinancialEvent object,
) {
  object.id = id;
}

extension FinancialEventQueryWhereSort
    on QueryBuilder<FinancialEvent, FinancialEvent, QWhere> {
  QueryBuilder<FinancialEvent, FinancialEvent, QAfterWhere> anyId() {
    return QueryBuilder.apply(this, (query) {
      return query.addWhereClause(const IdWhereClause.any());
    });
  }

  QueryBuilder<FinancialEvent, FinancialEvent, QAfterWhere> anyTimestamp() {
    return QueryBuilder.apply(this, (query) {
      return query.addWhereClause(
        const IndexWhereClause.any(indexName: r'timestamp'),
      );
    });
  }
}

extension FinancialEventQueryWhere
    on QueryBuilder<FinancialEvent, FinancialEvent, QWhereClause> {
  QueryBuilder<FinancialEvent, FinancialEvent, QAfterWhereClause> idEqualTo(
    Id id,
  ) {
    return QueryBuilder.apply(this, (query) {
      return query.addWhereClause(IdWhereClause.between(lower: id, upper: id));
    });
  }

  QueryBuilder<FinancialEvent, FinancialEvent, QAfterWhereClause> idNotEqualTo(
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

  QueryBuilder<FinancialEvent, FinancialEvent, QAfterWhereClause> idGreaterThan(
    Id id, {
    bool include = false,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addWhereClause(
        IdWhereClause.greaterThan(lower: id, includeLower: include),
      );
    });
  }

  QueryBuilder<FinancialEvent, FinancialEvent, QAfterWhereClause> idLessThan(
    Id id, {
    bool include = false,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addWhereClause(
        IdWhereClause.lessThan(upper: id, includeUpper: include),
      );
    });
  }

  QueryBuilder<FinancialEvent, FinancialEvent, QAfterWhereClause> idBetween(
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

  QueryBuilder<FinancialEvent, FinancialEvent, QAfterWhereClause>
  timestampEqualTo(DateTime timestamp) {
    return QueryBuilder.apply(this, (query) {
      return query.addWhereClause(
        IndexWhereClause.equalTo(indexName: r'timestamp', value: [timestamp]),
      );
    });
  }

  QueryBuilder<FinancialEvent, FinancialEvent, QAfterWhereClause>
  timestampNotEqualTo(DateTime timestamp) {
    return QueryBuilder.apply(this, (query) {
      if (query.whereSort == Sort.asc) {
        return query
            .addWhereClause(
              IndexWhereClause.between(
                indexName: r'timestamp',
                lower: [],
                upper: [timestamp],
                includeUpper: false,
              ),
            )
            .addWhereClause(
              IndexWhereClause.between(
                indexName: r'timestamp',
                lower: [timestamp],
                includeLower: false,
                upper: [],
              ),
            );
      } else {
        return query
            .addWhereClause(
              IndexWhereClause.between(
                indexName: r'timestamp',
                lower: [timestamp],
                includeLower: false,
                upper: [],
              ),
            )
            .addWhereClause(
              IndexWhereClause.between(
                indexName: r'timestamp',
                lower: [],
                upper: [timestamp],
                includeUpper: false,
              ),
            );
      }
    });
  }

  QueryBuilder<FinancialEvent, FinancialEvent, QAfterWhereClause>
  timestampGreaterThan(DateTime timestamp, {bool include = false}) {
    return QueryBuilder.apply(this, (query) {
      return query.addWhereClause(
        IndexWhereClause.between(
          indexName: r'timestamp',
          lower: [timestamp],
          includeLower: include,
          upper: [],
        ),
      );
    });
  }

  QueryBuilder<FinancialEvent, FinancialEvent, QAfterWhereClause>
  timestampLessThan(DateTime timestamp, {bool include = false}) {
    return QueryBuilder.apply(this, (query) {
      return query.addWhereClause(
        IndexWhereClause.between(
          indexName: r'timestamp',
          lower: [],
          upper: [timestamp],
          includeUpper: include,
        ),
      );
    });
  }

  QueryBuilder<FinancialEvent, FinancialEvent, QAfterWhereClause>
  timestampBetween(
    DateTime lowerTimestamp,
    DateTime upperTimestamp, {
    bool includeLower = true,
    bool includeUpper = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addWhereClause(
        IndexWhereClause.between(
          indexName: r'timestamp',
          lower: [lowerTimestamp],
          includeLower: includeLower,
          upper: [upperTimestamp],
          includeUpper: includeUpper,
        ),
      );
    });
  }

  QueryBuilder<FinancialEvent, FinancialEvent, QAfterWhereClause>
  categoryEqualTo(String category) {
    return QueryBuilder.apply(this, (query) {
      return query.addWhereClause(
        IndexWhereClause.equalTo(indexName: r'category', value: [category]),
      );
    });
  }

  QueryBuilder<FinancialEvent, FinancialEvent, QAfterWhereClause>
  categoryNotEqualTo(String category) {
    return QueryBuilder.apply(this, (query) {
      if (query.whereSort == Sort.asc) {
        return query
            .addWhereClause(
              IndexWhereClause.between(
                indexName: r'category',
                lower: [],
                upper: [category],
                includeUpper: false,
              ),
            )
            .addWhereClause(
              IndexWhereClause.between(
                indexName: r'category',
                lower: [category],
                includeLower: false,
                upper: [],
              ),
            );
      } else {
        return query
            .addWhereClause(
              IndexWhereClause.between(
                indexName: r'category',
                lower: [category],
                includeLower: false,
                upper: [],
              ),
            )
            .addWhereClause(
              IndexWhereClause.between(
                indexName: r'category',
                lower: [],
                upper: [category],
                includeUpper: false,
              ),
            );
      }
    });
  }

  QueryBuilder<FinancialEvent, FinancialEvent, QAfterWhereClause>
  referenceNumberIsNull() {
    return QueryBuilder.apply(this, (query) {
      return query.addWhereClause(
        IndexWhereClause.equalTo(indexName: r'referenceNumber', value: [null]),
      );
    });
  }

  QueryBuilder<FinancialEvent, FinancialEvent, QAfterWhereClause>
  referenceNumberIsNotNull() {
    return QueryBuilder.apply(this, (query) {
      return query.addWhereClause(
        IndexWhereClause.between(
          indexName: r'referenceNumber',
          lower: [null],
          includeLower: false,
          upper: [],
        ),
      );
    });
  }

  QueryBuilder<FinancialEvent, FinancialEvent, QAfterWhereClause>
  referenceNumberEqualTo(String? referenceNumber) {
    return QueryBuilder.apply(this, (query) {
      return query.addWhereClause(
        IndexWhereClause.equalTo(
          indexName: r'referenceNumber',
          value: [referenceNumber],
        ),
      );
    });
  }

  QueryBuilder<FinancialEvent, FinancialEvent, QAfterWhereClause>
  referenceNumberNotEqualTo(String? referenceNumber) {
    return QueryBuilder.apply(this, (query) {
      if (query.whereSort == Sort.asc) {
        return query
            .addWhereClause(
              IndexWhereClause.between(
                indexName: r'referenceNumber',
                lower: [],
                upper: [referenceNumber],
                includeUpper: false,
              ),
            )
            .addWhereClause(
              IndexWhereClause.between(
                indexName: r'referenceNumber',
                lower: [referenceNumber],
                includeLower: false,
                upper: [],
              ),
            );
      } else {
        return query
            .addWhereClause(
              IndexWhereClause.between(
                indexName: r'referenceNumber',
                lower: [referenceNumber],
                includeLower: false,
                upper: [],
              ),
            )
            .addWhereClause(
              IndexWhereClause.between(
                indexName: r'referenceNumber',
                lower: [],
                upper: [referenceNumber],
                includeUpper: false,
              ),
            );
      }
    });
  }

  QueryBuilder<FinancialEvent, FinancialEvent, QAfterWhereClause>
  utrRrnIsNull() {
    return QueryBuilder.apply(this, (query) {
      return query.addWhereClause(
        IndexWhereClause.equalTo(indexName: r'utrRrn', value: [null]),
      );
    });
  }

  QueryBuilder<FinancialEvent, FinancialEvent, QAfterWhereClause>
  utrRrnIsNotNull() {
    return QueryBuilder.apply(this, (query) {
      return query.addWhereClause(
        IndexWhereClause.between(
          indexName: r'utrRrn',
          lower: [null],
          includeLower: false,
          upper: [],
        ),
      );
    });
  }

  QueryBuilder<FinancialEvent, FinancialEvent, QAfterWhereClause> utrRrnEqualTo(
    String? utrRrn,
  ) {
    return QueryBuilder.apply(this, (query) {
      return query.addWhereClause(
        IndexWhereClause.equalTo(indexName: r'utrRrn', value: [utrRrn]),
      );
    });
  }

  QueryBuilder<FinancialEvent, FinancialEvent, QAfterWhereClause>
  utrRrnNotEqualTo(String? utrRrn) {
    return QueryBuilder.apply(this, (query) {
      if (query.whereSort == Sort.asc) {
        return query
            .addWhereClause(
              IndexWhereClause.between(
                indexName: r'utrRrn',
                lower: [],
                upper: [utrRrn],
                includeUpper: false,
              ),
            )
            .addWhereClause(
              IndexWhereClause.between(
                indexName: r'utrRrn',
                lower: [utrRrn],
                includeLower: false,
                upper: [],
              ),
            );
      } else {
        return query
            .addWhereClause(
              IndexWhereClause.between(
                indexName: r'utrRrn',
                lower: [utrRrn],
                includeLower: false,
                upper: [],
              ),
            )
            .addWhereClause(
              IndexWhereClause.between(
                indexName: r'utrRrn',
                lower: [],
                upper: [utrRrn],
                includeUpper: false,
              ),
            );
      }
    });
  }

  QueryBuilder<FinancialEvent, FinancialEvent, QAfterWhereClause>
  accountLast4IsNull() {
    return QueryBuilder.apply(this, (query) {
      return query.addWhereClause(
        IndexWhereClause.equalTo(indexName: r'accountLast4', value: [null]),
      );
    });
  }

  QueryBuilder<FinancialEvent, FinancialEvent, QAfterWhereClause>
  accountLast4IsNotNull() {
    return QueryBuilder.apply(this, (query) {
      return query.addWhereClause(
        IndexWhereClause.between(
          indexName: r'accountLast4',
          lower: [null],
          includeLower: false,
          upper: [],
        ),
      );
    });
  }

  QueryBuilder<FinancialEvent, FinancialEvent, QAfterWhereClause>
  accountLast4EqualTo(String? accountLast4) {
    return QueryBuilder.apply(this, (query) {
      return query.addWhereClause(
        IndexWhereClause.equalTo(
          indexName: r'accountLast4',
          value: [accountLast4],
        ),
      );
    });
  }

  QueryBuilder<FinancialEvent, FinancialEvent, QAfterWhereClause>
  accountLast4NotEqualTo(String? accountLast4) {
    return QueryBuilder.apply(this, (query) {
      if (query.whereSort == Sort.asc) {
        return query
            .addWhereClause(
              IndexWhereClause.between(
                indexName: r'accountLast4',
                lower: [],
                upper: [accountLast4],
                includeUpper: false,
              ),
            )
            .addWhereClause(
              IndexWhereClause.between(
                indexName: r'accountLast4',
                lower: [accountLast4],
                includeLower: false,
                upper: [],
              ),
            );
      } else {
        return query
            .addWhereClause(
              IndexWhereClause.between(
                indexName: r'accountLast4',
                lower: [accountLast4],
                includeLower: false,
                upper: [],
              ),
            )
            .addWhereClause(
              IndexWhereClause.between(
                indexName: r'accountLast4',
                lower: [],
                upper: [accountLast4],
                includeUpper: false,
              ),
            );
      }
    });
  }

  QueryBuilder<FinancialEvent, FinancialEvent, QAfterWhereClause>
  rawHashEqualTo(String rawHash) {
    return QueryBuilder.apply(this, (query) {
      return query.addWhereClause(
        IndexWhereClause.equalTo(indexName: r'rawHash', value: [rawHash]),
      );
    });
  }

  QueryBuilder<FinancialEvent, FinancialEvent, QAfterWhereClause>
  rawHashNotEqualTo(String rawHash) {
    return QueryBuilder.apply(this, (query) {
      if (query.whereSort == Sort.asc) {
        return query
            .addWhereClause(
              IndexWhereClause.between(
                indexName: r'rawHash',
                lower: [],
                upper: [rawHash],
                includeUpper: false,
              ),
            )
            .addWhereClause(
              IndexWhereClause.between(
                indexName: r'rawHash',
                lower: [rawHash],
                includeLower: false,
                upper: [],
              ),
            );
      } else {
        return query
            .addWhereClause(
              IndexWhereClause.between(
                indexName: r'rawHash',
                lower: [rawHash],
                includeLower: false,
                upper: [],
              ),
            )
            .addWhereClause(
              IndexWhereClause.between(
                indexName: r'rawHash',
                lower: [],
                upper: [rawHash],
                includeUpper: false,
              ),
            );
      }
    });
  }
}

extension FinancialEventQueryFilter
    on QueryBuilder<FinancialEvent, FinancialEvent, QFilterCondition> {
  QueryBuilder<FinancialEvent, FinancialEvent, QAfterFilterCondition>
  accountLast4IsNull() {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        const FilterCondition.isNull(property: r'accountLast4'),
      );
    });
  }

  QueryBuilder<FinancialEvent, FinancialEvent, QAfterFilterCondition>
  accountLast4IsNotNull() {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        const FilterCondition.isNotNull(property: r'accountLast4'),
      );
    });
  }

  QueryBuilder<FinancialEvent, FinancialEvent, QAfterFilterCondition>
  accountLast4EqualTo(String? value, {bool caseSensitive = true}) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.equalTo(
          property: r'accountLast4',
          value: value,
          caseSensitive: caseSensitive,
        ),
      );
    });
  }

  QueryBuilder<FinancialEvent, FinancialEvent, QAfterFilterCondition>
  accountLast4GreaterThan(
    String? value, {
    bool include = false,
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.greaterThan(
          include: include,
          property: r'accountLast4',
          value: value,
          caseSensitive: caseSensitive,
        ),
      );
    });
  }

  QueryBuilder<FinancialEvent, FinancialEvent, QAfterFilterCondition>
  accountLast4LessThan(
    String? value, {
    bool include = false,
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.lessThan(
          include: include,
          property: r'accountLast4',
          value: value,
          caseSensitive: caseSensitive,
        ),
      );
    });
  }

  QueryBuilder<FinancialEvent, FinancialEvent, QAfterFilterCondition>
  accountLast4Between(
    String? lower,
    String? upper, {
    bool includeLower = true,
    bool includeUpper = true,
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.between(
          property: r'accountLast4',
          lower: lower,
          includeLower: includeLower,
          upper: upper,
          includeUpper: includeUpper,
          caseSensitive: caseSensitive,
        ),
      );
    });
  }

  QueryBuilder<FinancialEvent, FinancialEvent, QAfterFilterCondition>
  accountLast4StartsWith(String value, {bool caseSensitive = true}) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.startsWith(
          property: r'accountLast4',
          value: value,
          caseSensitive: caseSensitive,
        ),
      );
    });
  }

  QueryBuilder<FinancialEvent, FinancialEvent, QAfterFilterCondition>
  accountLast4EndsWith(String value, {bool caseSensitive = true}) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.endsWith(
          property: r'accountLast4',
          value: value,
          caseSensitive: caseSensitive,
        ),
      );
    });
  }

  QueryBuilder<FinancialEvent, FinancialEvent, QAfterFilterCondition>
  accountLast4Contains(String value, {bool caseSensitive = true}) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.contains(
          property: r'accountLast4',
          value: value,
          caseSensitive: caseSensitive,
        ),
      );
    });
  }

  QueryBuilder<FinancialEvent, FinancialEvent, QAfterFilterCondition>
  accountLast4Matches(String pattern, {bool caseSensitive = true}) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.matches(
          property: r'accountLast4',
          wildcard: pattern,
          caseSensitive: caseSensitive,
        ),
      );
    });
  }

  QueryBuilder<FinancialEvent, FinancialEvent, QAfterFilterCondition>
  accountLast4IsEmpty() {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.equalTo(property: r'accountLast4', value: ''),
      );
    });
  }

  QueryBuilder<FinancialEvent, FinancialEvent, QAfterFilterCondition>
  accountLast4IsNotEmpty() {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.greaterThan(property: r'accountLast4', value: ''),
      );
    });
  }

  QueryBuilder<FinancialEvent, FinancialEvent, QAfterFilterCondition>
  amountEqualTo(double value, {double epsilon = Query.epsilon}) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.equalTo(
          property: r'amount',
          value: value,

          epsilon: epsilon,
        ),
      );
    });
  }

  QueryBuilder<FinancialEvent, FinancialEvent, QAfterFilterCondition>
  amountGreaterThan(
    double value, {
    bool include = false,
    double epsilon = Query.epsilon,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.greaterThan(
          include: include,
          property: r'amount',
          value: value,

          epsilon: epsilon,
        ),
      );
    });
  }

  QueryBuilder<FinancialEvent, FinancialEvent, QAfterFilterCondition>
  amountLessThan(
    double value, {
    bool include = false,
    double epsilon = Query.epsilon,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.lessThan(
          include: include,
          property: r'amount',
          value: value,

          epsilon: epsilon,
        ),
      );
    });
  }

  QueryBuilder<FinancialEvent, FinancialEvent, QAfterFilterCondition>
  amountBetween(
    double lower,
    double upper, {
    bool includeLower = true,
    bool includeUpper = true,
    double epsilon = Query.epsilon,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.between(
          property: r'amount',
          lower: lower,
          includeLower: includeLower,
          upper: upper,
          includeUpper: includeUpper,

          epsilon: epsilon,
        ),
      );
    });
  }

  QueryBuilder<FinancialEvent, FinancialEvent, QAfterFilterCondition>
  categoryEqualTo(String value, {bool caseSensitive = true}) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.equalTo(
          property: r'category',
          value: value,
          caseSensitive: caseSensitive,
        ),
      );
    });
  }

  QueryBuilder<FinancialEvent, FinancialEvent, QAfterFilterCondition>
  categoryGreaterThan(
    String value, {
    bool include = false,
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.greaterThan(
          include: include,
          property: r'category',
          value: value,
          caseSensitive: caseSensitive,
        ),
      );
    });
  }

  QueryBuilder<FinancialEvent, FinancialEvent, QAfterFilterCondition>
  categoryLessThan(
    String value, {
    bool include = false,
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.lessThan(
          include: include,
          property: r'category',
          value: value,
          caseSensitive: caseSensitive,
        ),
      );
    });
  }

  QueryBuilder<FinancialEvent, FinancialEvent, QAfterFilterCondition>
  categoryBetween(
    String lower,
    String upper, {
    bool includeLower = true,
    bool includeUpper = true,
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.between(
          property: r'category',
          lower: lower,
          includeLower: includeLower,
          upper: upper,
          includeUpper: includeUpper,
          caseSensitive: caseSensitive,
        ),
      );
    });
  }

  QueryBuilder<FinancialEvent, FinancialEvent, QAfterFilterCondition>
  categoryStartsWith(String value, {bool caseSensitive = true}) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.startsWith(
          property: r'category',
          value: value,
          caseSensitive: caseSensitive,
        ),
      );
    });
  }

  QueryBuilder<FinancialEvent, FinancialEvent, QAfterFilterCondition>
  categoryEndsWith(String value, {bool caseSensitive = true}) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.endsWith(
          property: r'category',
          value: value,
          caseSensitive: caseSensitive,
        ),
      );
    });
  }

  QueryBuilder<FinancialEvent, FinancialEvent, QAfterFilterCondition>
  categoryContains(String value, {bool caseSensitive = true}) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.contains(
          property: r'category',
          value: value,
          caseSensitive: caseSensitive,
        ),
      );
    });
  }

  QueryBuilder<FinancialEvent, FinancialEvent, QAfterFilterCondition>
  categoryMatches(String pattern, {bool caseSensitive = true}) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.matches(
          property: r'category',
          wildcard: pattern,
          caseSensitive: caseSensitive,
        ),
      );
    });
  }

  QueryBuilder<FinancialEvent, FinancialEvent, QAfterFilterCondition>
  categoryIsEmpty() {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.equalTo(property: r'category', value: ''),
      );
    });
  }

  QueryBuilder<FinancialEvent, FinancialEvent, QAfterFilterCondition>
  categoryIsNotEmpty() {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.greaterThan(property: r'category', value: ''),
      );
    });
  }

  QueryBuilder<FinancialEvent, FinancialEvent, QAfterFilterCondition>
  confidenceEqualTo(String value, {bool caseSensitive = true}) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.equalTo(
          property: r'confidence',
          value: value,
          caseSensitive: caseSensitive,
        ),
      );
    });
  }

  QueryBuilder<FinancialEvent, FinancialEvent, QAfterFilterCondition>
  confidenceGreaterThan(
    String value, {
    bool include = false,
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.greaterThan(
          include: include,
          property: r'confidence',
          value: value,
          caseSensitive: caseSensitive,
        ),
      );
    });
  }

  QueryBuilder<FinancialEvent, FinancialEvent, QAfterFilterCondition>
  confidenceLessThan(
    String value, {
    bool include = false,
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.lessThan(
          include: include,
          property: r'confidence',
          value: value,
          caseSensitive: caseSensitive,
        ),
      );
    });
  }

  QueryBuilder<FinancialEvent, FinancialEvent, QAfterFilterCondition>
  confidenceBetween(
    String lower,
    String upper, {
    bool includeLower = true,
    bool includeUpper = true,
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.between(
          property: r'confidence',
          lower: lower,
          includeLower: includeLower,
          upper: upper,
          includeUpper: includeUpper,
          caseSensitive: caseSensitive,
        ),
      );
    });
  }

  QueryBuilder<FinancialEvent, FinancialEvent, QAfterFilterCondition>
  confidenceStartsWith(String value, {bool caseSensitive = true}) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.startsWith(
          property: r'confidence',
          value: value,
          caseSensitive: caseSensitive,
        ),
      );
    });
  }

  QueryBuilder<FinancialEvent, FinancialEvent, QAfterFilterCondition>
  confidenceEndsWith(String value, {bool caseSensitive = true}) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.endsWith(
          property: r'confidence',
          value: value,
          caseSensitive: caseSensitive,
        ),
      );
    });
  }

  QueryBuilder<FinancialEvent, FinancialEvent, QAfterFilterCondition>
  confidenceContains(String value, {bool caseSensitive = true}) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.contains(
          property: r'confidence',
          value: value,
          caseSensitive: caseSensitive,
        ),
      );
    });
  }

  QueryBuilder<FinancialEvent, FinancialEvent, QAfterFilterCondition>
  confidenceMatches(String pattern, {bool caseSensitive = true}) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.matches(
          property: r'confidence',
          wildcard: pattern,
          caseSensitive: caseSensitive,
        ),
      );
    });
  }

  QueryBuilder<FinancialEvent, FinancialEvent, QAfterFilterCondition>
  confidenceIsEmpty() {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.equalTo(property: r'confidence', value: ''),
      );
    });
  }

  QueryBuilder<FinancialEvent, FinancialEvent, QAfterFilterCondition>
  confidenceIsNotEmpty() {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.greaterThan(property: r'confidence', value: ''),
      );
    });
  }

  QueryBuilder<FinancialEvent, FinancialEvent, QAfterFilterCondition>
  contactNameIsNull() {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        const FilterCondition.isNull(property: r'contactName'),
      );
    });
  }

  QueryBuilder<FinancialEvent, FinancialEvent, QAfterFilterCondition>
  contactNameIsNotNull() {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        const FilterCondition.isNotNull(property: r'contactName'),
      );
    });
  }

  QueryBuilder<FinancialEvent, FinancialEvent, QAfterFilterCondition>
  contactNameEqualTo(String? value, {bool caseSensitive = true}) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.equalTo(
          property: r'contactName',
          value: value,
          caseSensitive: caseSensitive,
        ),
      );
    });
  }

  QueryBuilder<FinancialEvent, FinancialEvent, QAfterFilterCondition>
  contactNameGreaterThan(
    String? value, {
    bool include = false,
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.greaterThan(
          include: include,
          property: r'contactName',
          value: value,
          caseSensitive: caseSensitive,
        ),
      );
    });
  }

  QueryBuilder<FinancialEvent, FinancialEvent, QAfterFilterCondition>
  contactNameLessThan(
    String? value, {
    bool include = false,
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.lessThan(
          include: include,
          property: r'contactName',
          value: value,
          caseSensitive: caseSensitive,
        ),
      );
    });
  }

  QueryBuilder<FinancialEvent, FinancialEvent, QAfterFilterCondition>
  contactNameBetween(
    String? lower,
    String? upper, {
    bool includeLower = true,
    bool includeUpper = true,
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.between(
          property: r'contactName',
          lower: lower,
          includeLower: includeLower,
          upper: upper,
          includeUpper: includeUpper,
          caseSensitive: caseSensitive,
        ),
      );
    });
  }

  QueryBuilder<FinancialEvent, FinancialEvent, QAfterFilterCondition>
  contactNameStartsWith(String value, {bool caseSensitive = true}) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.startsWith(
          property: r'contactName',
          value: value,
          caseSensitive: caseSensitive,
        ),
      );
    });
  }

  QueryBuilder<FinancialEvent, FinancialEvent, QAfterFilterCondition>
  contactNameEndsWith(String value, {bool caseSensitive = true}) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.endsWith(
          property: r'contactName',
          value: value,
          caseSensitive: caseSensitive,
        ),
      );
    });
  }

  QueryBuilder<FinancialEvent, FinancialEvent, QAfterFilterCondition>
  contactNameContains(String value, {bool caseSensitive = true}) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.contains(
          property: r'contactName',
          value: value,
          caseSensitive: caseSensitive,
        ),
      );
    });
  }

  QueryBuilder<FinancialEvent, FinancialEvent, QAfterFilterCondition>
  contactNameMatches(String pattern, {bool caseSensitive = true}) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.matches(
          property: r'contactName',
          wildcard: pattern,
          caseSensitive: caseSensitive,
        ),
      );
    });
  }

  QueryBuilder<FinancialEvent, FinancialEvent, QAfterFilterCondition>
  contactNameIsEmpty() {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.equalTo(property: r'contactName', value: ''),
      );
    });
  }

  QueryBuilder<FinancialEvent, FinancialEvent, QAfterFilterCondition>
  contactNameIsNotEmpty() {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.greaterThan(property: r'contactName', value: ''),
      );
    });
  }

  QueryBuilder<FinancialEvent, FinancialEvent, QAfterFilterCondition>
  currencyEqualTo(String value, {bool caseSensitive = true}) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.equalTo(
          property: r'currency',
          value: value,
          caseSensitive: caseSensitive,
        ),
      );
    });
  }

  QueryBuilder<FinancialEvent, FinancialEvent, QAfterFilterCondition>
  currencyGreaterThan(
    String value, {
    bool include = false,
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.greaterThan(
          include: include,
          property: r'currency',
          value: value,
          caseSensitive: caseSensitive,
        ),
      );
    });
  }

  QueryBuilder<FinancialEvent, FinancialEvent, QAfterFilterCondition>
  currencyLessThan(
    String value, {
    bool include = false,
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.lessThan(
          include: include,
          property: r'currency',
          value: value,
          caseSensitive: caseSensitive,
        ),
      );
    });
  }

  QueryBuilder<FinancialEvent, FinancialEvent, QAfterFilterCondition>
  currencyBetween(
    String lower,
    String upper, {
    bool includeLower = true,
    bool includeUpper = true,
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.between(
          property: r'currency',
          lower: lower,
          includeLower: includeLower,
          upper: upper,
          includeUpper: includeUpper,
          caseSensitive: caseSensitive,
        ),
      );
    });
  }

  QueryBuilder<FinancialEvent, FinancialEvent, QAfterFilterCondition>
  currencyStartsWith(String value, {bool caseSensitive = true}) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.startsWith(
          property: r'currency',
          value: value,
          caseSensitive: caseSensitive,
        ),
      );
    });
  }

  QueryBuilder<FinancialEvent, FinancialEvent, QAfterFilterCondition>
  currencyEndsWith(String value, {bool caseSensitive = true}) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.endsWith(
          property: r'currency',
          value: value,
          caseSensitive: caseSensitive,
        ),
      );
    });
  }

  QueryBuilder<FinancialEvent, FinancialEvent, QAfterFilterCondition>
  currencyContains(String value, {bool caseSensitive = true}) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.contains(
          property: r'currency',
          value: value,
          caseSensitive: caseSensitive,
        ),
      );
    });
  }

  QueryBuilder<FinancialEvent, FinancialEvent, QAfterFilterCondition>
  currencyMatches(String pattern, {bool caseSensitive = true}) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.matches(
          property: r'currency',
          wildcard: pattern,
          caseSensitive: caseSensitive,
        ),
      );
    });
  }

  QueryBuilder<FinancialEvent, FinancialEvent, QAfterFilterCondition>
  currencyIsEmpty() {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.equalTo(property: r'currency', value: ''),
      );
    });
  }

  QueryBuilder<FinancialEvent, FinancialEvent, QAfterFilterCondition>
  currencyIsNotEmpty() {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.greaterThan(property: r'currency', value: ''),
      );
    });
  }

  QueryBuilder<FinancialEvent, FinancialEvent, QAfterFilterCondition>
  destinationAccountIdIsNull() {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        const FilterCondition.isNull(property: r'destinationAccountId'),
      );
    });
  }

  QueryBuilder<FinancialEvent, FinancialEvent, QAfterFilterCondition>
  destinationAccountIdIsNotNull() {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        const FilterCondition.isNotNull(property: r'destinationAccountId'),
      );
    });
  }

  QueryBuilder<FinancialEvent, FinancialEvent, QAfterFilterCondition>
  destinationAccountIdEqualTo(int? value) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.equalTo(
          property: r'destinationAccountId',
          value: value,
        ),
      );
    });
  }

  QueryBuilder<FinancialEvent, FinancialEvent, QAfterFilterCondition>
  destinationAccountIdGreaterThan(int? value, {bool include = false}) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.greaterThan(
          include: include,
          property: r'destinationAccountId',
          value: value,
        ),
      );
    });
  }

  QueryBuilder<FinancialEvent, FinancialEvent, QAfterFilterCondition>
  destinationAccountIdLessThan(int? value, {bool include = false}) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.lessThan(
          include: include,
          property: r'destinationAccountId',
          value: value,
        ),
      );
    });
  }

  QueryBuilder<FinancialEvent, FinancialEvent, QAfterFilterCondition>
  destinationAccountIdBetween(
    int? lower,
    int? upper, {
    bool includeLower = true,
    bool includeUpper = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.between(
          property: r'destinationAccountId',
          lower: lower,
          includeLower: includeLower,
          upper: upper,
          includeUpper: includeUpper,
        ),
      );
    });
  }

  QueryBuilder<FinancialEvent, FinancialEvent, QAfterFilterCondition>
  emojiEqualTo(String value, {bool caseSensitive = true}) {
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

  QueryBuilder<FinancialEvent, FinancialEvent, QAfterFilterCondition>
  emojiGreaterThan(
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

  QueryBuilder<FinancialEvent, FinancialEvent, QAfterFilterCondition>
  emojiLessThan(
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

  QueryBuilder<FinancialEvent, FinancialEvent, QAfterFilterCondition>
  emojiBetween(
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

  QueryBuilder<FinancialEvent, FinancialEvent, QAfterFilterCondition>
  emojiStartsWith(String value, {bool caseSensitive = true}) {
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

  QueryBuilder<FinancialEvent, FinancialEvent, QAfterFilterCondition>
  emojiEndsWith(String value, {bool caseSensitive = true}) {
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

  QueryBuilder<FinancialEvent, FinancialEvent, QAfterFilterCondition>
  emojiContains(String value, {bool caseSensitive = true}) {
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

  QueryBuilder<FinancialEvent, FinancialEvent, QAfterFilterCondition>
  emojiMatches(String pattern, {bool caseSensitive = true}) {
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

  QueryBuilder<FinancialEvent, FinancialEvent, QAfterFilterCondition>
  emojiIsEmpty() {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.equalTo(property: r'emoji', value: ''),
      );
    });
  }

  QueryBuilder<FinancialEvent, FinancialEvent, QAfterFilterCondition>
  emojiIsNotEmpty() {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.greaterThan(property: r'emoji', value: ''),
      );
    });
  }

  QueryBuilder<FinancialEvent, FinancialEvent, QAfterFilterCondition>
  foreignAmountIsNull() {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        const FilterCondition.isNull(property: r'foreignAmount'),
      );
    });
  }

  QueryBuilder<FinancialEvent, FinancialEvent, QAfterFilterCondition>
  foreignAmountIsNotNull() {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        const FilterCondition.isNotNull(property: r'foreignAmount'),
      );
    });
  }

  QueryBuilder<FinancialEvent, FinancialEvent, QAfterFilterCondition>
  foreignAmountEqualTo(double? value, {double epsilon = Query.epsilon}) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.equalTo(
          property: r'foreignAmount',
          value: value,

          epsilon: epsilon,
        ),
      );
    });
  }

  QueryBuilder<FinancialEvent, FinancialEvent, QAfterFilterCondition>
  foreignAmountGreaterThan(
    double? value, {
    bool include = false,
    double epsilon = Query.epsilon,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.greaterThan(
          include: include,
          property: r'foreignAmount',
          value: value,

          epsilon: epsilon,
        ),
      );
    });
  }

  QueryBuilder<FinancialEvent, FinancialEvent, QAfterFilterCondition>
  foreignAmountLessThan(
    double? value, {
    bool include = false,
    double epsilon = Query.epsilon,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.lessThan(
          include: include,
          property: r'foreignAmount',
          value: value,

          epsilon: epsilon,
        ),
      );
    });
  }

  QueryBuilder<FinancialEvent, FinancialEvent, QAfterFilterCondition>
  foreignAmountBetween(
    double? lower,
    double? upper, {
    bool includeLower = true,
    bool includeUpper = true,
    double epsilon = Query.epsilon,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.between(
          property: r'foreignAmount',
          lower: lower,
          includeLower: includeLower,
          upper: upper,
          includeUpper: includeUpper,

          epsilon: epsilon,
        ),
      );
    });
  }

  QueryBuilder<FinancialEvent, FinancialEvent, QAfterFilterCondition>
  foreignCurrencyIsNull() {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        const FilterCondition.isNull(property: r'foreignCurrency'),
      );
    });
  }

  QueryBuilder<FinancialEvent, FinancialEvent, QAfterFilterCondition>
  foreignCurrencyIsNotNull() {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        const FilterCondition.isNotNull(property: r'foreignCurrency'),
      );
    });
  }

  QueryBuilder<FinancialEvent, FinancialEvent, QAfterFilterCondition>
  foreignCurrencyEqualTo(String? value, {bool caseSensitive = true}) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.equalTo(
          property: r'foreignCurrency',
          value: value,
          caseSensitive: caseSensitive,
        ),
      );
    });
  }

  QueryBuilder<FinancialEvent, FinancialEvent, QAfterFilterCondition>
  foreignCurrencyGreaterThan(
    String? value, {
    bool include = false,
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.greaterThan(
          include: include,
          property: r'foreignCurrency',
          value: value,
          caseSensitive: caseSensitive,
        ),
      );
    });
  }

  QueryBuilder<FinancialEvent, FinancialEvent, QAfterFilterCondition>
  foreignCurrencyLessThan(
    String? value, {
    bool include = false,
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.lessThan(
          include: include,
          property: r'foreignCurrency',
          value: value,
          caseSensitive: caseSensitive,
        ),
      );
    });
  }

  QueryBuilder<FinancialEvent, FinancialEvent, QAfterFilterCondition>
  foreignCurrencyBetween(
    String? lower,
    String? upper, {
    bool includeLower = true,
    bool includeUpper = true,
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.between(
          property: r'foreignCurrency',
          lower: lower,
          includeLower: includeLower,
          upper: upper,
          includeUpper: includeUpper,
          caseSensitive: caseSensitive,
        ),
      );
    });
  }

  QueryBuilder<FinancialEvent, FinancialEvent, QAfterFilterCondition>
  foreignCurrencyStartsWith(String value, {bool caseSensitive = true}) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.startsWith(
          property: r'foreignCurrency',
          value: value,
          caseSensitive: caseSensitive,
        ),
      );
    });
  }

  QueryBuilder<FinancialEvent, FinancialEvent, QAfterFilterCondition>
  foreignCurrencyEndsWith(String value, {bool caseSensitive = true}) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.endsWith(
          property: r'foreignCurrency',
          value: value,
          caseSensitive: caseSensitive,
        ),
      );
    });
  }

  QueryBuilder<FinancialEvent, FinancialEvent, QAfterFilterCondition>
  foreignCurrencyContains(String value, {bool caseSensitive = true}) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.contains(
          property: r'foreignCurrency',
          value: value,
          caseSensitive: caseSensitive,
        ),
      );
    });
  }

  QueryBuilder<FinancialEvent, FinancialEvent, QAfterFilterCondition>
  foreignCurrencyMatches(String pattern, {bool caseSensitive = true}) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.matches(
          property: r'foreignCurrency',
          wildcard: pattern,
          caseSensitive: caseSensitive,
        ),
      );
    });
  }

  QueryBuilder<FinancialEvent, FinancialEvent, QAfterFilterCondition>
  foreignCurrencyIsEmpty() {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.equalTo(property: r'foreignCurrency', value: ''),
      );
    });
  }

  QueryBuilder<FinancialEvent, FinancialEvent, QAfterFilterCondition>
  foreignCurrencyIsNotEmpty() {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.greaterThan(property: r'foreignCurrency', value: ''),
      );
    });
  }

  QueryBuilder<FinancialEvent, FinancialEvent, QAfterFilterCondition> idEqualTo(
    Id value,
  ) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.equalTo(property: r'id', value: value),
      );
    });
  }

  QueryBuilder<FinancialEvent, FinancialEvent, QAfterFilterCondition>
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

  QueryBuilder<FinancialEvent, FinancialEvent, QAfterFilterCondition>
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

  QueryBuilder<FinancialEvent, FinancialEvent, QAfterFilterCondition> idBetween(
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

  QueryBuilder<FinancialEvent, FinancialEvent, QAfterFilterCondition>
  isRecurringEqualTo(bool value) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.equalTo(property: r'isRecurring', value: value),
      );
    });
  }

  QueryBuilder<FinancialEvent, FinancialEvent, QAfterFilterCondition>
  isSelfTransferEqualTo(bool value) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.equalTo(property: r'isSelfTransfer', value: value),
      );
    });
  }

  QueryBuilder<FinancialEvent, FinancialEvent, QAfterFilterCondition>
  merchantOrEntityEqualTo(String value, {bool caseSensitive = true}) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.equalTo(
          property: r'merchantOrEntity',
          value: value,
          caseSensitive: caseSensitive,
        ),
      );
    });
  }

  QueryBuilder<FinancialEvent, FinancialEvent, QAfterFilterCondition>
  merchantOrEntityGreaterThan(
    String value, {
    bool include = false,
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.greaterThan(
          include: include,
          property: r'merchantOrEntity',
          value: value,
          caseSensitive: caseSensitive,
        ),
      );
    });
  }

  QueryBuilder<FinancialEvent, FinancialEvent, QAfterFilterCondition>
  merchantOrEntityLessThan(
    String value, {
    bool include = false,
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.lessThan(
          include: include,
          property: r'merchantOrEntity',
          value: value,
          caseSensitive: caseSensitive,
        ),
      );
    });
  }

  QueryBuilder<FinancialEvent, FinancialEvent, QAfterFilterCondition>
  merchantOrEntityBetween(
    String lower,
    String upper, {
    bool includeLower = true,
    bool includeUpper = true,
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.between(
          property: r'merchantOrEntity',
          lower: lower,
          includeLower: includeLower,
          upper: upper,
          includeUpper: includeUpper,
          caseSensitive: caseSensitive,
        ),
      );
    });
  }

  QueryBuilder<FinancialEvent, FinancialEvent, QAfterFilterCondition>
  merchantOrEntityStartsWith(String value, {bool caseSensitive = true}) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.startsWith(
          property: r'merchantOrEntity',
          value: value,
          caseSensitive: caseSensitive,
        ),
      );
    });
  }

  QueryBuilder<FinancialEvent, FinancialEvent, QAfterFilterCondition>
  merchantOrEntityEndsWith(String value, {bool caseSensitive = true}) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.endsWith(
          property: r'merchantOrEntity',
          value: value,
          caseSensitive: caseSensitive,
        ),
      );
    });
  }

  QueryBuilder<FinancialEvent, FinancialEvent, QAfterFilterCondition>
  merchantOrEntityContains(String value, {bool caseSensitive = true}) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.contains(
          property: r'merchantOrEntity',
          value: value,
          caseSensitive: caseSensitive,
        ),
      );
    });
  }

  QueryBuilder<FinancialEvent, FinancialEvent, QAfterFilterCondition>
  merchantOrEntityMatches(String pattern, {bool caseSensitive = true}) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.matches(
          property: r'merchantOrEntity',
          wildcard: pattern,
          caseSensitive: caseSensitive,
        ),
      );
    });
  }

  QueryBuilder<FinancialEvent, FinancialEvent, QAfterFilterCondition>
  merchantOrEntityIsEmpty() {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.equalTo(property: r'merchantOrEntity', value: ''),
      );
    });
  }

  QueryBuilder<FinancialEvent, FinancialEvent, QAfterFilterCondition>
  merchantOrEntityIsNotEmpty() {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.greaterThan(property: r'merchantOrEntity', value: ''),
      );
    });
  }

  QueryBuilder<FinancialEvent, FinancialEvent, QAfterFilterCondition>
  needsReviewEqualTo(bool value) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.equalTo(property: r'needsReview', value: value),
      );
    });
  }

  QueryBuilder<FinancialEvent, FinancialEvent, QAfterFilterCondition>
  notesEqualTo(String value, {bool caseSensitive = true}) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.equalTo(
          property: r'notes',
          value: value,
          caseSensitive: caseSensitive,
        ),
      );
    });
  }

  QueryBuilder<FinancialEvent, FinancialEvent, QAfterFilterCondition>
  notesGreaterThan(
    String value, {
    bool include = false,
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.greaterThan(
          include: include,
          property: r'notes',
          value: value,
          caseSensitive: caseSensitive,
        ),
      );
    });
  }

  QueryBuilder<FinancialEvent, FinancialEvent, QAfterFilterCondition>
  notesLessThan(
    String value, {
    bool include = false,
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.lessThan(
          include: include,
          property: r'notes',
          value: value,
          caseSensitive: caseSensitive,
        ),
      );
    });
  }

  QueryBuilder<FinancialEvent, FinancialEvent, QAfterFilterCondition>
  notesBetween(
    String lower,
    String upper, {
    bool includeLower = true,
    bool includeUpper = true,
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.between(
          property: r'notes',
          lower: lower,
          includeLower: includeLower,
          upper: upper,
          includeUpper: includeUpper,
          caseSensitive: caseSensitive,
        ),
      );
    });
  }

  QueryBuilder<FinancialEvent, FinancialEvent, QAfterFilterCondition>
  notesStartsWith(String value, {bool caseSensitive = true}) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.startsWith(
          property: r'notes',
          value: value,
          caseSensitive: caseSensitive,
        ),
      );
    });
  }

  QueryBuilder<FinancialEvent, FinancialEvent, QAfterFilterCondition>
  notesEndsWith(String value, {bool caseSensitive = true}) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.endsWith(
          property: r'notes',
          value: value,
          caseSensitive: caseSensitive,
        ),
      );
    });
  }

  QueryBuilder<FinancialEvent, FinancialEvent, QAfterFilterCondition>
  notesContains(String value, {bool caseSensitive = true}) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.contains(
          property: r'notes',
          value: value,
          caseSensitive: caseSensitive,
        ),
      );
    });
  }

  QueryBuilder<FinancialEvent, FinancialEvent, QAfterFilterCondition>
  notesMatches(String pattern, {bool caseSensitive = true}) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.matches(
          property: r'notes',
          wildcard: pattern,
          caseSensitive: caseSensitive,
        ),
      );
    });
  }

  QueryBuilder<FinancialEvent, FinancialEvent, QAfterFilterCondition>
  notesIsEmpty() {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.equalTo(property: r'notes', value: ''),
      );
    });
  }

  QueryBuilder<FinancialEvent, FinancialEvent, QAfterFilterCondition>
  notesIsNotEmpty() {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.greaterThan(property: r'notes', value: ''),
      );
    });
  }

  QueryBuilder<FinancialEvent, FinancialEvent, QAfterFilterCondition>
  payeeEditedEqualTo(bool value) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.equalTo(property: r'payeeEdited', value: value),
      );
    });
  }

  QueryBuilder<FinancialEvent, FinancialEvent, QAfterFilterCondition>
  plannedPaymentIdIsNull() {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        const FilterCondition.isNull(property: r'plannedPaymentId'),
      );
    });
  }

  QueryBuilder<FinancialEvent, FinancialEvent, QAfterFilterCondition>
  plannedPaymentIdIsNotNull() {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        const FilterCondition.isNotNull(property: r'plannedPaymentId'),
      );
    });
  }

  QueryBuilder<FinancialEvent, FinancialEvent, QAfterFilterCondition>
  plannedPaymentIdEqualTo(int? value) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.equalTo(property: r'plannedPaymentId', value: value),
      );
    });
  }

  QueryBuilder<FinancialEvent, FinancialEvent, QAfterFilterCondition>
  plannedPaymentIdGreaterThan(int? value, {bool include = false}) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.greaterThan(
          include: include,
          property: r'plannedPaymentId',
          value: value,
        ),
      );
    });
  }

  QueryBuilder<FinancialEvent, FinancialEvent, QAfterFilterCondition>
  plannedPaymentIdLessThan(int? value, {bool include = false}) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.lessThan(
          include: include,
          property: r'plannedPaymentId',
          value: value,
        ),
      );
    });
  }

  QueryBuilder<FinancialEvent, FinancialEvent, QAfterFilterCondition>
  plannedPaymentIdBetween(
    int? lower,
    int? upper, {
    bool includeLower = true,
    bool includeUpper = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.between(
          property: r'plannedPaymentId',
          lower: lower,
          includeLower: includeLower,
          upper: upper,
          includeUpper: includeUpper,
        ),
      );
    });
  }

  QueryBuilder<FinancialEvent, FinancialEvent, QAfterFilterCondition>
  rawHashEqualTo(String value, {bool caseSensitive = true}) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.equalTo(
          property: r'rawHash',
          value: value,
          caseSensitive: caseSensitive,
        ),
      );
    });
  }

  QueryBuilder<FinancialEvent, FinancialEvent, QAfterFilterCondition>
  rawHashGreaterThan(
    String value, {
    bool include = false,
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.greaterThan(
          include: include,
          property: r'rawHash',
          value: value,
          caseSensitive: caseSensitive,
        ),
      );
    });
  }

  QueryBuilder<FinancialEvent, FinancialEvent, QAfterFilterCondition>
  rawHashLessThan(
    String value, {
    bool include = false,
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.lessThan(
          include: include,
          property: r'rawHash',
          value: value,
          caseSensitive: caseSensitive,
        ),
      );
    });
  }

  QueryBuilder<FinancialEvent, FinancialEvent, QAfterFilterCondition>
  rawHashBetween(
    String lower,
    String upper, {
    bool includeLower = true,
    bool includeUpper = true,
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.between(
          property: r'rawHash',
          lower: lower,
          includeLower: includeLower,
          upper: upper,
          includeUpper: includeUpper,
          caseSensitive: caseSensitive,
        ),
      );
    });
  }

  QueryBuilder<FinancialEvent, FinancialEvent, QAfterFilterCondition>
  rawHashStartsWith(String value, {bool caseSensitive = true}) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.startsWith(
          property: r'rawHash',
          value: value,
          caseSensitive: caseSensitive,
        ),
      );
    });
  }

  QueryBuilder<FinancialEvent, FinancialEvent, QAfterFilterCondition>
  rawHashEndsWith(String value, {bool caseSensitive = true}) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.endsWith(
          property: r'rawHash',
          value: value,
          caseSensitive: caseSensitive,
        ),
      );
    });
  }

  QueryBuilder<FinancialEvent, FinancialEvent, QAfterFilterCondition>
  rawHashContains(String value, {bool caseSensitive = true}) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.contains(
          property: r'rawHash',
          value: value,
          caseSensitive: caseSensitive,
        ),
      );
    });
  }

  QueryBuilder<FinancialEvent, FinancialEvent, QAfterFilterCondition>
  rawHashMatches(String pattern, {bool caseSensitive = true}) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.matches(
          property: r'rawHash',
          wildcard: pattern,
          caseSensitive: caseSensitive,
        ),
      );
    });
  }

  QueryBuilder<FinancialEvent, FinancialEvent, QAfterFilterCondition>
  rawHashIsEmpty() {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.equalTo(property: r'rawHash', value: ''),
      );
    });
  }

  QueryBuilder<FinancialEvent, FinancialEvent, QAfterFilterCondition>
  rawHashIsNotEmpty() {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.greaterThan(property: r'rawHash', value: ''),
      );
    });
  }

  QueryBuilder<FinancialEvent, FinancialEvent, QAfterFilterCondition>
  rawTransactionIdIsNull() {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        const FilterCondition.isNull(property: r'rawTransactionId'),
      );
    });
  }

  QueryBuilder<FinancialEvent, FinancialEvent, QAfterFilterCondition>
  rawTransactionIdIsNotNull() {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        const FilterCondition.isNotNull(property: r'rawTransactionId'),
      );
    });
  }

  QueryBuilder<FinancialEvent, FinancialEvent, QAfterFilterCondition>
  rawTransactionIdEqualTo(int? value) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.equalTo(property: r'rawTransactionId', value: value),
      );
    });
  }

  QueryBuilder<FinancialEvent, FinancialEvent, QAfterFilterCondition>
  rawTransactionIdGreaterThan(int? value, {bool include = false}) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.greaterThan(
          include: include,
          property: r'rawTransactionId',
          value: value,
        ),
      );
    });
  }

  QueryBuilder<FinancialEvent, FinancialEvent, QAfterFilterCondition>
  rawTransactionIdLessThan(int? value, {bool include = false}) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.lessThan(
          include: include,
          property: r'rawTransactionId',
          value: value,
        ),
      );
    });
  }

  QueryBuilder<FinancialEvent, FinancialEvent, QAfterFilterCondition>
  rawTransactionIdBetween(
    int? lower,
    int? upper, {
    bool includeLower = true,
    bool includeUpper = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.between(
          property: r'rawTransactionId',
          lower: lower,
          includeLower: includeLower,
          upper: upper,
          includeUpper: includeUpper,
        ),
      );
    });
  }

  QueryBuilder<FinancialEvent, FinancialEvent, QAfterFilterCondition>
  referenceNumberIsNull() {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        const FilterCondition.isNull(property: r'referenceNumber'),
      );
    });
  }

  QueryBuilder<FinancialEvent, FinancialEvent, QAfterFilterCondition>
  referenceNumberIsNotNull() {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        const FilterCondition.isNotNull(property: r'referenceNumber'),
      );
    });
  }

  QueryBuilder<FinancialEvent, FinancialEvent, QAfterFilterCondition>
  referenceNumberEqualTo(String? value, {bool caseSensitive = true}) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.equalTo(
          property: r'referenceNumber',
          value: value,
          caseSensitive: caseSensitive,
        ),
      );
    });
  }

  QueryBuilder<FinancialEvent, FinancialEvent, QAfterFilterCondition>
  referenceNumberGreaterThan(
    String? value, {
    bool include = false,
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.greaterThan(
          include: include,
          property: r'referenceNumber',
          value: value,
          caseSensitive: caseSensitive,
        ),
      );
    });
  }

  QueryBuilder<FinancialEvent, FinancialEvent, QAfterFilterCondition>
  referenceNumberLessThan(
    String? value, {
    bool include = false,
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.lessThan(
          include: include,
          property: r'referenceNumber',
          value: value,
          caseSensitive: caseSensitive,
        ),
      );
    });
  }

  QueryBuilder<FinancialEvent, FinancialEvent, QAfterFilterCondition>
  referenceNumberBetween(
    String? lower,
    String? upper, {
    bool includeLower = true,
    bool includeUpper = true,
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.between(
          property: r'referenceNumber',
          lower: lower,
          includeLower: includeLower,
          upper: upper,
          includeUpper: includeUpper,
          caseSensitive: caseSensitive,
        ),
      );
    });
  }

  QueryBuilder<FinancialEvent, FinancialEvent, QAfterFilterCondition>
  referenceNumberStartsWith(String value, {bool caseSensitive = true}) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.startsWith(
          property: r'referenceNumber',
          value: value,
          caseSensitive: caseSensitive,
        ),
      );
    });
  }

  QueryBuilder<FinancialEvent, FinancialEvent, QAfterFilterCondition>
  referenceNumberEndsWith(String value, {bool caseSensitive = true}) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.endsWith(
          property: r'referenceNumber',
          value: value,
          caseSensitive: caseSensitive,
        ),
      );
    });
  }

  QueryBuilder<FinancialEvent, FinancialEvent, QAfterFilterCondition>
  referenceNumberContains(String value, {bool caseSensitive = true}) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.contains(
          property: r'referenceNumber',
          value: value,
          caseSensitive: caseSensitive,
        ),
      );
    });
  }

  QueryBuilder<FinancialEvent, FinancialEvent, QAfterFilterCondition>
  referenceNumberMatches(String pattern, {bool caseSensitive = true}) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.matches(
          property: r'referenceNumber',
          wildcard: pattern,
          caseSensitive: caseSensitive,
        ),
      );
    });
  }

  QueryBuilder<FinancialEvent, FinancialEvent, QAfterFilterCondition>
  referenceNumberIsEmpty() {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.equalTo(property: r'referenceNumber', value: ''),
      );
    });
  }

  QueryBuilder<FinancialEvent, FinancialEvent, QAfterFilterCondition>
  referenceNumberIsNotEmpty() {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.greaterThan(property: r'referenceNumber', value: ''),
      );
    });
  }

  QueryBuilder<FinancialEvent, FinancialEvent, QAfterFilterCondition>
  sourceEqualTo(String value, {bool caseSensitive = true}) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.equalTo(
          property: r'source',
          value: value,
          caseSensitive: caseSensitive,
        ),
      );
    });
  }

  QueryBuilder<FinancialEvent, FinancialEvent, QAfterFilterCondition>
  sourceGreaterThan(
    String value, {
    bool include = false,
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.greaterThan(
          include: include,
          property: r'source',
          value: value,
          caseSensitive: caseSensitive,
        ),
      );
    });
  }

  QueryBuilder<FinancialEvent, FinancialEvent, QAfterFilterCondition>
  sourceLessThan(
    String value, {
    bool include = false,
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.lessThan(
          include: include,
          property: r'source',
          value: value,
          caseSensitive: caseSensitive,
        ),
      );
    });
  }

  QueryBuilder<FinancialEvent, FinancialEvent, QAfterFilterCondition>
  sourceBetween(
    String lower,
    String upper, {
    bool includeLower = true,
    bool includeUpper = true,
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.between(
          property: r'source',
          lower: lower,
          includeLower: includeLower,
          upper: upper,
          includeUpper: includeUpper,
          caseSensitive: caseSensitive,
        ),
      );
    });
  }

  QueryBuilder<FinancialEvent, FinancialEvent, QAfterFilterCondition>
  sourceStartsWith(String value, {bool caseSensitive = true}) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.startsWith(
          property: r'source',
          value: value,
          caseSensitive: caseSensitive,
        ),
      );
    });
  }

  QueryBuilder<FinancialEvent, FinancialEvent, QAfterFilterCondition>
  sourceEndsWith(String value, {bool caseSensitive = true}) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.endsWith(
          property: r'source',
          value: value,
          caseSensitive: caseSensitive,
        ),
      );
    });
  }

  QueryBuilder<FinancialEvent, FinancialEvent, QAfterFilterCondition>
  sourceContains(String value, {bool caseSensitive = true}) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.contains(
          property: r'source',
          value: value,
          caseSensitive: caseSensitive,
        ),
      );
    });
  }

  QueryBuilder<FinancialEvent, FinancialEvent, QAfterFilterCondition>
  sourceMatches(String pattern, {bool caseSensitive = true}) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.matches(
          property: r'source',
          wildcard: pattern,
          caseSensitive: caseSensitive,
        ),
      );
    });
  }

  QueryBuilder<FinancialEvent, FinancialEvent, QAfterFilterCondition>
  sourceIsEmpty() {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.equalTo(property: r'source', value: ''),
      );
    });
  }

  QueryBuilder<FinancialEvent, FinancialEvent, QAfterFilterCondition>
  sourceIsNotEmpty() {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.greaterThan(property: r'source', value: ''),
      );
    });
  }

  QueryBuilder<FinancialEvent, FinancialEvent, QAfterFilterCondition>
  sourceAccountIdIsNull() {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        const FilterCondition.isNull(property: r'sourceAccountId'),
      );
    });
  }

  QueryBuilder<FinancialEvent, FinancialEvent, QAfterFilterCondition>
  sourceAccountIdIsNotNull() {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        const FilterCondition.isNotNull(property: r'sourceAccountId'),
      );
    });
  }

  QueryBuilder<FinancialEvent, FinancialEvent, QAfterFilterCondition>
  sourceAccountIdEqualTo(int? value) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.equalTo(property: r'sourceAccountId', value: value),
      );
    });
  }

  QueryBuilder<FinancialEvent, FinancialEvent, QAfterFilterCondition>
  sourceAccountIdGreaterThan(int? value, {bool include = false}) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.greaterThan(
          include: include,
          property: r'sourceAccountId',
          value: value,
        ),
      );
    });
  }

  QueryBuilder<FinancialEvent, FinancialEvent, QAfterFilterCondition>
  sourceAccountIdLessThan(int? value, {bool include = false}) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.lessThan(
          include: include,
          property: r'sourceAccountId',
          value: value,
        ),
      );
    });
  }

  QueryBuilder<FinancialEvent, FinancialEvent, QAfterFilterCondition>
  sourceAccountIdBetween(
    int? lower,
    int? upper, {
    bool includeLower = true,
    bool includeUpper = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.between(
          property: r'sourceAccountId',
          lower: lower,
          includeLower: includeLower,
          upper: upper,
          includeUpper: includeUpper,
        ),
      );
    });
  }

  QueryBuilder<FinancialEvent, FinancialEvent, QAfterFilterCondition>
  timestampEqualTo(DateTime value) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.equalTo(property: r'timestamp', value: value),
      );
    });
  }

  QueryBuilder<FinancialEvent, FinancialEvent, QAfterFilterCondition>
  timestampGreaterThan(DateTime value, {bool include = false}) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.greaterThan(
          include: include,
          property: r'timestamp',
          value: value,
        ),
      );
    });
  }

  QueryBuilder<FinancialEvent, FinancialEvent, QAfterFilterCondition>
  timestampLessThan(DateTime value, {bool include = false}) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.lessThan(
          include: include,
          property: r'timestamp',
          value: value,
        ),
      );
    });
  }

  QueryBuilder<FinancialEvent, FinancialEvent, QAfterFilterCondition>
  timestampBetween(
    DateTime lower,
    DateTime upper, {
    bool includeLower = true,
    bool includeUpper = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.between(
          property: r'timestamp',
          lower: lower,
          includeLower: includeLower,
          upper: upper,
          includeUpper: includeUpper,
        ),
      );
    });
  }

  QueryBuilder<FinancialEvent, FinancialEvent, QAfterFilterCondition>
  typeEqualTo(FinancialEventType value) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.equalTo(property: r'type', value: value),
      );
    });
  }

  QueryBuilder<FinancialEvent, FinancialEvent, QAfterFilterCondition>
  typeGreaterThan(FinancialEventType value, {bool include = false}) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.greaterThan(
          include: include,
          property: r'type',
          value: value,
        ),
      );
    });
  }

  QueryBuilder<FinancialEvent, FinancialEvent, QAfterFilterCondition>
  typeLessThan(FinancialEventType value, {bool include = false}) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.lessThan(
          include: include,
          property: r'type',
          value: value,
        ),
      );
    });
  }

  QueryBuilder<FinancialEvent, FinancialEvent, QAfterFilterCondition>
  typeBetween(
    FinancialEventType lower,
    FinancialEventType upper, {
    bool includeLower = true,
    bool includeUpper = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.between(
          property: r'type',
          lower: lower,
          includeLower: includeLower,
          upper: upper,
          includeUpper: includeUpper,
        ),
      );
    });
  }

  QueryBuilder<FinancialEvent, FinancialEvent, QAfterFilterCondition>
  utrRrnIsNull() {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        const FilterCondition.isNull(property: r'utrRrn'),
      );
    });
  }

  QueryBuilder<FinancialEvent, FinancialEvent, QAfterFilterCondition>
  utrRrnIsNotNull() {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        const FilterCondition.isNotNull(property: r'utrRrn'),
      );
    });
  }

  QueryBuilder<FinancialEvent, FinancialEvent, QAfterFilterCondition>
  utrRrnEqualTo(String? value, {bool caseSensitive = true}) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.equalTo(
          property: r'utrRrn',
          value: value,
          caseSensitive: caseSensitive,
        ),
      );
    });
  }

  QueryBuilder<FinancialEvent, FinancialEvent, QAfterFilterCondition>
  utrRrnGreaterThan(
    String? value, {
    bool include = false,
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.greaterThan(
          include: include,
          property: r'utrRrn',
          value: value,
          caseSensitive: caseSensitive,
        ),
      );
    });
  }

  QueryBuilder<FinancialEvent, FinancialEvent, QAfterFilterCondition>
  utrRrnLessThan(
    String? value, {
    bool include = false,
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.lessThan(
          include: include,
          property: r'utrRrn',
          value: value,
          caseSensitive: caseSensitive,
        ),
      );
    });
  }

  QueryBuilder<FinancialEvent, FinancialEvent, QAfterFilterCondition>
  utrRrnBetween(
    String? lower,
    String? upper, {
    bool includeLower = true,
    bool includeUpper = true,
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.between(
          property: r'utrRrn',
          lower: lower,
          includeLower: includeLower,
          upper: upper,
          includeUpper: includeUpper,
          caseSensitive: caseSensitive,
        ),
      );
    });
  }

  QueryBuilder<FinancialEvent, FinancialEvent, QAfterFilterCondition>
  utrRrnStartsWith(String value, {bool caseSensitive = true}) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.startsWith(
          property: r'utrRrn',
          value: value,
          caseSensitive: caseSensitive,
        ),
      );
    });
  }

  QueryBuilder<FinancialEvent, FinancialEvent, QAfterFilterCondition>
  utrRrnEndsWith(String value, {bool caseSensitive = true}) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.endsWith(
          property: r'utrRrn',
          value: value,
          caseSensitive: caseSensitive,
        ),
      );
    });
  }

  QueryBuilder<FinancialEvent, FinancialEvent, QAfterFilterCondition>
  utrRrnContains(String value, {bool caseSensitive = true}) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.contains(
          property: r'utrRrn',
          value: value,
          caseSensitive: caseSensitive,
        ),
      );
    });
  }

  QueryBuilder<FinancialEvent, FinancialEvent, QAfterFilterCondition>
  utrRrnMatches(String pattern, {bool caseSensitive = true}) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.matches(
          property: r'utrRrn',
          wildcard: pattern,
          caseSensitive: caseSensitive,
        ),
      );
    });
  }

  QueryBuilder<FinancialEvent, FinancialEvent, QAfterFilterCondition>
  utrRrnIsEmpty() {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.equalTo(property: r'utrRrn', value: ''),
      );
    });
  }

  QueryBuilder<FinancialEvent, FinancialEvent, QAfterFilterCondition>
  utrRrnIsNotEmpty() {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.greaterThan(property: r'utrRrn', value: ''),
      );
    });
  }

  QueryBuilder<FinancialEvent, FinancialEvent, QAfterFilterCondition>
  vpaOrMerchantEqualTo(String value, {bool caseSensitive = true}) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.equalTo(
          property: r'vpaOrMerchant',
          value: value,
          caseSensitive: caseSensitive,
        ),
      );
    });
  }

  QueryBuilder<FinancialEvent, FinancialEvent, QAfterFilterCondition>
  vpaOrMerchantGreaterThan(
    String value, {
    bool include = false,
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.greaterThan(
          include: include,
          property: r'vpaOrMerchant',
          value: value,
          caseSensitive: caseSensitive,
        ),
      );
    });
  }

  QueryBuilder<FinancialEvent, FinancialEvent, QAfterFilterCondition>
  vpaOrMerchantLessThan(
    String value, {
    bool include = false,
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.lessThan(
          include: include,
          property: r'vpaOrMerchant',
          value: value,
          caseSensitive: caseSensitive,
        ),
      );
    });
  }

  QueryBuilder<FinancialEvent, FinancialEvent, QAfterFilterCondition>
  vpaOrMerchantBetween(
    String lower,
    String upper, {
    bool includeLower = true,
    bool includeUpper = true,
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.between(
          property: r'vpaOrMerchant',
          lower: lower,
          includeLower: includeLower,
          upper: upper,
          includeUpper: includeUpper,
          caseSensitive: caseSensitive,
        ),
      );
    });
  }

  QueryBuilder<FinancialEvent, FinancialEvent, QAfterFilterCondition>
  vpaOrMerchantStartsWith(String value, {bool caseSensitive = true}) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.startsWith(
          property: r'vpaOrMerchant',
          value: value,
          caseSensitive: caseSensitive,
        ),
      );
    });
  }

  QueryBuilder<FinancialEvent, FinancialEvent, QAfterFilterCondition>
  vpaOrMerchantEndsWith(String value, {bool caseSensitive = true}) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.endsWith(
          property: r'vpaOrMerchant',
          value: value,
          caseSensitive: caseSensitive,
        ),
      );
    });
  }

  QueryBuilder<FinancialEvent, FinancialEvent, QAfterFilterCondition>
  vpaOrMerchantContains(String value, {bool caseSensitive = true}) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.contains(
          property: r'vpaOrMerchant',
          value: value,
          caseSensitive: caseSensitive,
        ),
      );
    });
  }

  QueryBuilder<FinancialEvent, FinancialEvent, QAfterFilterCondition>
  vpaOrMerchantMatches(String pattern, {bool caseSensitive = true}) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.matches(
          property: r'vpaOrMerchant',
          wildcard: pattern,
          caseSensitive: caseSensitive,
        ),
      );
    });
  }

  QueryBuilder<FinancialEvent, FinancialEvent, QAfterFilterCondition>
  vpaOrMerchantIsEmpty() {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.equalTo(property: r'vpaOrMerchant', value: ''),
      );
    });
  }

  QueryBuilder<FinancialEvent, FinancialEvent, QAfterFilterCondition>
  vpaOrMerchantIsNotEmpty() {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.greaterThan(property: r'vpaOrMerchant', value: ''),
      );
    });
  }
}

extension FinancialEventQueryObject
    on QueryBuilder<FinancialEvent, FinancialEvent, QFilterCondition> {}

extension FinancialEventQueryLinks
    on QueryBuilder<FinancialEvent, FinancialEvent, QFilterCondition> {}

extension FinancialEventQuerySortBy
    on QueryBuilder<FinancialEvent, FinancialEvent, QSortBy> {
  QueryBuilder<FinancialEvent, FinancialEvent, QAfterSortBy>
  sortByAccountLast4() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'accountLast4', Sort.asc);
    });
  }

  QueryBuilder<FinancialEvent, FinancialEvent, QAfterSortBy>
  sortByAccountLast4Desc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'accountLast4', Sort.desc);
    });
  }

  QueryBuilder<FinancialEvent, FinancialEvent, QAfterSortBy> sortByAmount() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'amount', Sort.asc);
    });
  }

  QueryBuilder<FinancialEvent, FinancialEvent, QAfterSortBy>
  sortByAmountDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'amount', Sort.desc);
    });
  }

  QueryBuilder<FinancialEvent, FinancialEvent, QAfterSortBy> sortByCategory() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'category', Sort.asc);
    });
  }

  QueryBuilder<FinancialEvent, FinancialEvent, QAfterSortBy>
  sortByCategoryDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'category', Sort.desc);
    });
  }

  QueryBuilder<FinancialEvent, FinancialEvent, QAfterSortBy>
  sortByConfidence() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'confidence', Sort.asc);
    });
  }

  QueryBuilder<FinancialEvent, FinancialEvent, QAfterSortBy>
  sortByConfidenceDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'confidence', Sort.desc);
    });
  }

  QueryBuilder<FinancialEvent, FinancialEvent, QAfterSortBy>
  sortByContactName() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'contactName', Sort.asc);
    });
  }

  QueryBuilder<FinancialEvent, FinancialEvent, QAfterSortBy>
  sortByContactNameDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'contactName', Sort.desc);
    });
  }

  QueryBuilder<FinancialEvent, FinancialEvent, QAfterSortBy> sortByCurrency() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'currency', Sort.asc);
    });
  }

  QueryBuilder<FinancialEvent, FinancialEvent, QAfterSortBy>
  sortByCurrencyDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'currency', Sort.desc);
    });
  }

  QueryBuilder<FinancialEvent, FinancialEvent, QAfterSortBy>
  sortByDestinationAccountId() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'destinationAccountId', Sort.asc);
    });
  }

  QueryBuilder<FinancialEvent, FinancialEvent, QAfterSortBy>
  sortByDestinationAccountIdDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'destinationAccountId', Sort.desc);
    });
  }

  QueryBuilder<FinancialEvent, FinancialEvent, QAfterSortBy> sortByEmoji() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'emoji', Sort.asc);
    });
  }

  QueryBuilder<FinancialEvent, FinancialEvent, QAfterSortBy> sortByEmojiDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'emoji', Sort.desc);
    });
  }

  QueryBuilder<FinancialEvent, FinancialEvent, QAfterSortBy>
  sortByForeignAmount() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'foreignAmount', Sort.asc);
    });
  }

  QueryBuilder<FinancialEvent, FinancialEvent, QAfterSortBy>
  sortByForeignAmountDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'foreignAmount', Sort.desc);
    });
  }

  QueryBuilder<FinancialEvent, FinancialEvent, QAfterSortBy>
  sortByForeignCurrency() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'foreignCurrency', Sort.asc);
    });
  }

  QueryBuilder<FinancialEvent, FinancialEvent, QAfterSortBy>
  sortByForeignCurrencyDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'foreignCurrency', Sort.desc);
    });
  }

  QueryBuilder<FinancialEvent, FinancialEvent, QAfterSortBy>
  sortByIsRecurring() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'isRecurring', Sort.asc);
    });
  }

  QueryBuilder<FinancialEvent, FinancialEvent, QAfterSortBy>
  sortByIsRecurringDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'isRecurring', Sort.desc);
    });
  }

  QueryBuilder<FinancialEvent, FinancialEvent, QAfterSortBy>
  sortByIsSelfTransfer() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'isSelfTransfer', Sort.asc);
    });
  }

  QueryBuilder<FinancialEvent, FinancialEvent, QAfterSortBy>
  sortByIsSelfTransferDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'isSelfTransfer', Sort.desc);
    });
  }

  QueryBuilder<FinancialEvent, FinancialEvent, QAfterSortBy>
  sortByMerchantOrEntity() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'merchantOrEntity', Sort.asc);
    });
  }

  QueryBuilder<FinancialEvent, FinancialEvent, QAfterSortBy>
  sortByMerchantOrEntityDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'merchantOrEntity', Sort.desc);
    });
  }

  QueryBuilder<FinancialEvent, FinancialEvent, QAfterSortBy>
  sortByNeedsReview() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'needsReview', Sort.asc);
    });
  }

  QueryBuilder<FinancialEvent, FinancialEvent, QAfterSortBy>
  sortByNeedsReviewDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'needsReview', Sort.desc);
    });
  }

  QueryBuilder<FinancialEvent, FinancialEvent, QAfterSortBy> sortByNotes() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'notes', Sort.asc);
    });
  }

  QueryBuilder<FinancialEvent, FinancialEvent, QAfterSortBy> sortByNotesDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'notes', Sort.desc);
    });
  }

  QueryBuilder<FinancialEvent, FinancialEvent, QAfterSortBy>
  sortByPayeeEdited() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'payeeEdited', Sort.asc);
    });
  }

  QueryBuilder<FinancialEvent, FinancialEvent, QAfterSortBy>
  sortByPayeeEditedDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'payeeEdited', Sort.desc);
    });
  }

  QueryBuilder<FinancialEvent, FinancialEvent, QAfterSortBy>
  sortByPlannedPaymentId() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'plannedPaymentId', Sort.asc);
    });
  }

  QueryBuilder<FinancialEvent, FinancialEvent, QAfterSortBy>
  sortByPlannedPaymentIdDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'plannedPaymentId', Sort.desc);
    });
  }

  QueryBuilder<FinancialEvent, FinancialEvent, QAfterSortBy> sortByRawHash() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'rawHash', Sort.asc);
    });
  }

  QueryBuilder<FinancialEvent, FinancialEvent, QAfterSortBy>
  sortByRawHashDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'rawHash', Sort.desc);
    });
  }

  QueryBuilder<FinancialEvent, FinancialEvent, QAfterSortBy>
  sortByRawTransactionId() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'rawTransactionId', Sort.asc);
    });
  }

  QueryBuilder<FinancialEvent, FinancialEvent, QAfterSortBy>
  sortByRawTransactionIdDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'rawTransactionId', Sort.desc);
    });
  }

  QueryBuilder<FinancialEvent, FinancialEvent, QAfterSortBy>
  sortByReferenceNumber() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'referenceNumber', Sort.asc);
    });
  }

  QueryBuilder<FinancialEvent, FinancialEvent, QAfterSortBy>
  sortByReferenceNumberDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'referenceNumber', Sort.desc);
    });
  }

  QueryBuilder<FinancialEvent, FinancialEvent, QAfterSortBy> sortBySource() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'source', Sort.asc);
    });
  }

  QueryBuilder<FinancialEvent, FinancialEvent, QAfterSortBy>
  sortBySourceDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'source', Sort.desc);
    });
  }

  QueryBuilder<FinancialEvent, FinancialEvent, QAfterSortBy>
  sortBySourceAccountId() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'sourceAccountId', Sort.asc);
    });
  }

  QueryBuilder<FinancialEvent, FinancialEvent, QAfterSortBy>
  sortBySourceAccountIdDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'sourceAccountId', Sort.desc);
    });
  }

  QueryBuilder<FinancialEvent, FinancialEvent, QAfterSortBy> sortByTimestamp() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'timestamp', Sort.asc);
    });
  }

  QueryBuilder<FinancialEvent, FinancialEvent, QAfterSortBy>
  sortByTimestampDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'timestamp', Sort.desc);
    });
  }

  QueryBuilder<FinancialEvent, FinancialEvent, QAfterSortBy> sortByType() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'type', Sort.asc);
    });
  }

  QueryBuilder<FinancialEvent, FinancialEvent, QAfterSortBy> sortByTypeDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'type', Sort.desc);
    });
  }

  QueryBuilder<FinancialEvent, FinancialEvent, QAfterSortBy> sortByUtrRrn() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'utrRrn', Sort.asc);
    });
  }

  QueryBuilder<FinancialEvent, FinancialEvent, QAfterSortBy>
  sortByUtrRrnDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'utrRrn', Sort.desc);
    });
  }

  QueryBuilder<FinancialEvent, FinancialEvent, QAfterSortBy>
  sortByVpaOrMerchant() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'vpaOrMerchant', Sort.asc);
    });
  }

  QueryBuilder<FinancialEvent, FinancialEvent, QAfterSortBy>
  sortByVpaOrMerchantDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'vpaOrMerchant', Sort.desc);
    });
  }
}

extension FinancialEventQuerySortThenBy
    on QueryBuilder<FinancialEvent, FinancialEvent, QSortThenBy> {
  QueryBuilder<FinancialEvent, FinancialEvent, QAfterSortBy>
  thenByAccountLast4() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'accountLast4', Sort.asc);
    });
  }

  QueryBuilder<FinancialEvent, FinancialEvent, QAfterSortBy>
  thenByAccountLast4Desc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'accountLast4', Sort.desc);
    });
  }

  QueryBuilder<FinancialEvent, FinancialEvent, QAfterSortBy> thenByAmount() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'amount', Sort.asc);
    });
  }

  QueryBuilder<FinancialEvent, FinancialEvent, QAfterSortBy>
  thenByAmountDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'amount', Sort.desc);
    });
  }

  QueryBuilder<FinancialEvent, FinancialEvent, QAfterSortBy> thenByCategory() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'category', Sort.asc);
    });
  }

  QueryBuilder<FinancialEvent, FinancialEvent, QAfterSortBy>
  thenByCategoryDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'category', Sort.desc);
    });
  }

  QueryBuilder<FinancialEvent, FinancialEvent, QAfterSortBy>
  thenByConfidence() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'confidence', Sort.asc);
    });
  }

  QueryBuilder<FinancialEvent, FinancialEvent, QAfterSortBy>
  thenByConfidenceDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'confidence', Sort.desc);
    });
  }

  QueryBuilder<FinancialEvent, FinancialEvent, QAfterSortBy>
  thenByContactName() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'contactName', Sort.asc);
    });
  }

  QueryBuilder<FinancialEvent, FinancialEvent, QAfterSortBy>
  thenByContactNameDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'contactName', Sort.desc);
    });
  }

  QueryBuilder<FinancialEvent, FinancialEvent, QAfterSortBy> thenByCurrency() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'currency', Sort.asc);
    });
  }

  QueryBuilder<FinancialEvent, FinancialEvent, QAfterSortBy>
  thenByCurrencyDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'currency', Sort.desc);
    });
  }

  QueryBuilder<FinancialEvent, FinancialEvent, QAfterSortBy>
  thenByDestinationAccountId() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'destinationAccountId', Sort.asc);
    });
  }

  QueryBuilder<FinancialEvent, FinancialEvent, QAfterSortBy>
  thenByDestinationAccountIdDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'destinationAccountId', Sort.desc);
    });
  }

  QueryBuilder<FinancialEvent, FinancialEvent, QAfterSortBy> thenByEmoji() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'emoji', Sort.asc);
    });
  }

  QueryBuilder<FinancialEvent, FinancialEvent, QAfterSortBy> thenByEmojiDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'emoji', Sort.desc);
    });
  }

  QueryBuilder<FinancialEvent, FinancialEvent, QAfterSortBy>
  thenByForeignAmount() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'foreignAmount', Sort.asc);
    });
  }

  QueryBuilder<FinancialEvent, FinancialEvent, QAfterSortBy>
  thenByForeignAmountDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'foreignAmount', Sort.desc);
    });
  }

  QueryBuilder<FinancialEvent, FinancialEvent, QAfterSortBy>
  thenByForeignCurrency() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'foreignCurrency', Sort.asc);
    });
  }

  QueryBuilder<FinancialEvent, FinancialEvent, QAfterSortBy>
  thenByForeignCurrencyDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'foreignCurrency', Sort.desc);
    });
  }

  QueryBuilder<FinancialEvent, FinancialEvent, QAfterSortBy> thenById() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'id', Sort.asc);
    });
  }

  QueryBuilder<FinancialEvent, FinancialEvent, QAfterSortBy> thenByIdDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'id', Sort.desc);
    });
  }

  QueryBuilder<FinancialEvent, FinancialEvent, QAfterSortBy>
  thenByIsRecurring() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'isRecurring', Sort.asc);
    });
  }

  QueryBuilder<FinancialEvent, FinancialEvent, QAfterSortBy>
  thenByIsRecurringDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'isRecurring', Sort.desc);
    });
  }

  QueryBuilder<FinancialEvent, FinancialEvent, QAfterSortBy>
  thenByIsSelfTransfer() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'isSelfTransfer', Sort.asc);
    });
  }

  QueryBuilder<FinancialEvent, FinancialEvent, QAfterSortBy>
  thenByIsSelfTransferDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'isSelfTransfer', Sort.desc);
    });
  }

  QueryBuilder<FinancialEvent, FinancialEvent, QAfterSortBy>
  thenByMerchantOrEntity() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'merchantOrEntity', Sort.asc);
    });
  }

  QueryBuilder<FinancialEvent, FinancialEvent, QAfterSortBy>
  thenByMerchantOrEntityDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'merchantOrEntity', Sort.desc);
    });
  }

  QueryBuilder<FinancialEvent, FinancialEvent, QAfterSortBy>
  thenByNeedsReview() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'needsReview', Sort.asc);
    });
  }

  QueryBuilder<FinancialEvent, FinancialEvent, QAfterSortBy>
  thenByNeedsReviewDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'needsReview', Sort.desc);
    });
  }

  QueryBuilder<FinancialEvent, FinancialEvent, QAfterSortBy> thenByNotes() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'notes', Sort.asc);
    });
  }

  QueryBuilder<FinancialEvent, FinancialEvent, QAfterSortBy> thenByNotesDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'notes', Sort.desc);
    });
  }

  QueryBuilder<FinancialEvent, FinancialEvent, QAfterSortBy>
  thenByPayeeEdited() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'payeeEdited', Sort.asc);
    });
  }

  QueryBuilder<FinancialEvent, FinancialEvent, QAfterSortBy>
  thenByPayeeEditedDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'payeeEdited', Sort.desc);
    });
  }

  QueryBuilder<FinancialEvent, FinancialEvent, QAfterSortBy>
  thenByPlannedPaymentId() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'plannedPaymentId', Sort.asc);
    });
  }

  QueryBuilder<FinancialEvent, FinancialEvent, QAfterSortBy>
  thenByPlannedPaymentIdDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'plannedPaymentId', Sort.desc);
    });
  }

  QueryBuilder<FinancialEvent, FinancialEvent, QAfterSortBy> thenByRawHash() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'rawHash', Sort.asc);
    });
  }

  QueryBuilder<FinancialEvent, FinancialEvent, QAfterSortBy>
  thenByRawHashDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'rawHash', Sort.desc);
    });
  }

  QueryBuilder<FinancialEvent, FinancialEvent, QAfterSortBy>
  thenByRawTransactionId() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'rawTransactionId', Sort.asc);
    });
  }

  QueryBuilder<FinancialEvent, FinancialEvent, QAfterSortBy>
  thenByRawTransactionIdDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'rawTransactionId', Sort.desc);
    });
  }

  QueryBuilder<FinancialEvent, FinancialEvent, QAfterSortBy>
  thenByReferenceNumber() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'referenceNumber', Sort.asc);
    });
  }

  QueryBuilder<FinancialEvent, FinancialEvent, QAfterSortBy>
  thenByReferenceNumberDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'referenceNumber', Sort.desc);
    });
  }

  QueryBuilder<FinancialEvent, FinancialEvent, QAfterSortBy> thenBySource() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'source', Sort.asc);
    });
  }

  QueryBuilder<FinancialEvent, FinancialEvent, QAfterSortBy>
  thenBySourceDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'source', Sort.desc);
    });
  }

  QueryBuilder<FinancialEvent, FinancialEvent, QAfterSortBy>
  thenBySourceAccountId() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'sourceAccountId', Sort.asc);
    });
  }

  QueryBuilder<FinancialEvent, FinancialEvent, QAfterSortBy>
  thenBySourceAccountIdDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'sourceAccountId', Sort.desc);
    });
  }

  QueryBuilder<FinancialEvent, FinancialEvent, QAfterSortBy> thenByTimestamp() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'timestamp', Sort.asc);
    });
  }

  QueryBuilder<FinancialEvent, FinancialEvent, QAfterSortBy>
  thenByTimestampDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'timestamp', Sort.desc);
    });
  }

  QueryBuilder<FinancialEvent, FinancialEvent, QAfterSortBy> thenByType() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'type', Sort.asc);
    });
  }

  QueryBuilder<FinancialEvent, FinancialEvent, QAfterSortBy> thenByTypeDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'type', Sort.desc);
    });
  }

  QueryBuilder<FinancialEvent, FinancialEvent, QAfterSortBy> thenByUtrRrn() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'utrRrn', Sort.asc);
    });
  }

  QueryBuilder<FinancialEvent, FinancialEvent, QAfterSortBy>
  thenByUtrRrnDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'utrRrn', Sort.desc);
    });
  }

  QueryBuilder<FinancialEvent, FinancialEvent, QAfterSortBy>
  thenByVpaOrMerchant() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'vpaOrMerchant', Sort.asc);
    });
  }

  QueryBuilder<FinancialEvent, FinancialEvent, QAfterSortBy>
  thenByVpaOrMerchantDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'vpaOrMerchant', Sort.desc);
    });
  }
}

extension FinancialEventQueryWhereDistinct
    on QueryBuilder<FinancialEvent, FinancialEvent, QDistinct> {
  QueryBuilder<FinancialEvent, FinancialEvent, QDistinct>
  distinctByAccountLast4({bool caseSensitive = true}) {
    return QueryBuilder.apply(this, (query) {
      return query.addDistinctBy(r'accountLast4', caseSensitive: caseSensitive);
    });
  }

  QueryBuilder<FinancialEvent, FinancialEvent, QDistinct> distinctByAmount() {
    return QueryBuilder.apply(this, (query) {
      return query.addDistinctBy(r'amount');
    });
  }

  QueryBuilder<FinancialEvent, FinancialEvent, QDistinct> distinctByCategory({
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addDistinctBy(r'category', caseSensitive: caseSensitive);
    });
  }

  QueryBuilder<FinancialEvent, FinancialEvent, QDistinct> distinctByConfidence({
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addDistinctBy(r'confidence', caseSensitive: caseSensitive);
    });
  }

  QueryBuilder<FinancialEvent, FinancialEvent, QDistinct>
  distinctByContactName({bool caseSensitive = true}) {
    return QueryBuilder.apply(this, (query) {
      return query.addDistinctBy(r'contactName', caseSensitive: caseSensitive);
    });
  }

  QueryBuilder<FinancialEvent, FinancialEvent, QDistinct> distinctByCurrency({
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addDistinctBy(r'currency', caseSensitive: caseSensitive);
    });
  }

  QueryBuilder<FinancialEvent, FinancialEvent, QDistinct>
  distinctByDestinationAccountId() {
    return QueryBuilder.apply(this, (query) {
      return query.addDistinctBy(r'destinationAccountId');
    });
  }

  QueryBuilder<FinancialEvent, FinancialEvent, QDistinct> distinctByEmoji({
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addDistinctBy(r'emoji', caseSensitive: caseSensitive);
    });
  }

  QueryBuilder<FinancialEvent, FinancialEvent, QDistinct>
  distinctByForeignAmount() {
    return QueryBuilder.apply(this, (query) {
      return query.addDistinctBy(r'foreignAmount');
    });
  }

  QueryBuilder<FinancialEvent, FinancialEvent, QDistinct>
  distinctByForeignCurrency({bool caseSensitive = true}) {
    return QueryBuilder.apply(this, (query) {
      return query.addDistinctBy(
        r'foreignCurrency',
        caseSensitive: caseSensitive,
      );
    });
  }

  QueryBuilder<FinancialEvent, FinancialEvent, QDistinct>
  distinctByIsRecurring() {
    return QueryBuilder.apply(this, (query) {
      return query.addDistinctBy(r'isRecurring');
    });
  }

  QueryBuilder<FinancialEvent, FinancialEvent, QDistinct>
  distinctByIsSelfTransfer() {
    return QueryBuilder.apply(this, (query) {
      return query.addDistinctBy(r'isSelfTransfer');
    });
  }

  QueryBuilder<FinancialEvent, FinancialEvent, QDistinct>
  distinctByMerchantOrEntity({bool caseSensitive = true}) {
    return QueryBuilder.apply(this, (query) {
      return query.addDistinctBy(
        r'merchantOrEntity',
        caseSensitive: caseSensitive,
      );
    });
  }

  QueryBuilder<FinancialEvent, FinancialEvent, QDistinct>
  distinctByNeedsReview() {
    return QueryBuilder.apply(this, (query) {
      return query.addDistinctBy(r'needsReview');
    });
  }

  QueryBuilder<FinancialEvent, FinancialEvent, QDistinct> distinctByNotes({
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addDistinctBy(r'notes', caseSensitive: caseSensitive);
    });
  }

  QueryBuilder<FinancialEvent, FinancialEvent, QDistinct>
  distinctByPayeeEdited() {
    return QueryBuilder.apply(this, (query) {
      return query.addDistinctBy(r'payeeEdited');
    });
  }

  QueryBuilder<FinancialEvent, FinancialEvent, QDistinct>
  distinctByPlannedPaymentId() {
    return QueryBuilder.apply(this, (query) {
      return query.addDistinctBy(r'plannedPaymentId');
    });
  }

  QueryBuilder<FinancialEvent, FinancialEvent, QDistinct> distinctByRawHash({
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addDistinctBy(r'rawHash', caseSensitive: caseSensitive);
    });
  }

  QueryBuilder<FinancialEvent, FinancialEvent, QDistinct>
  distinctByRawTransactionId() {
    return QueryBuilder.apply(this, (query) {
      return query.addDistinctBy(r'rawTransactionId');
    });
  }

  QueryBuilder<FinancialEvent, FinancialEvent, QDistinct>
  distinctByReferenceNumber({bool caseSensitive = true}) {
    return QueryBuilder.apply(this, (query) {
      return query.addDistinctBy(
        r'referenceNumber',
        caseSensitive: caseSensitive,
      );
    });
  }

  QueryBuilder<FinancialEvent, FinancialEvent, QDistinct> distinctBySource({
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addDistinctBy(r'source', caseSensitive: caseSensitive);
    });
  }

  QueryBuilder<FinancialEvent, FinancialEvent, QDistinct>
  distinctBySourceAccountId() {
    return QueryBuilder.apply(this, (query) {
      return query.addDistinctBy(r'sourceAccountId');
    });
  }

  QueryBuilder<FinancialEvent, FinancialEvent, QDistinct>
  distinctByTimestamp() {
    return QueryBuilder.apply(this, (query) {
      return query.addDistinctBy(r'timestamp');
    });
  }

  QueryBuilder<FinancialEvent, FinancialEvent, QDistinct> distinctByType() {
    return QueryBuilder.apply(this, (query) {
      return query.addDistinctBy(r'type');
    });
  }

  QueryBuilder<FinancialEvent, FinancialEvent, QDistinct> distinctByUtrRrn({
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addDistinctBy(r'utrRrn', caseSensitive: caseSensitive);
    });
  }

  QueryBuilder<FinancialEvent, FinancialEvent, QDistinct>
  distinctByVpaOrMerchant({bool caseSensitive = true}) {
    return QueryBuilder.apply(this, (query) {
      return query.addDistinctBy(
        r'vpaOrMerchant',
        caseSensitive: caseSensitive,
      );
    });
  }
}

extension FinancialEventQueryProperty
    on QueryBuilder<FinancialEvent, FinancialEvent, QQueryProperty> {
  QueryBuilder<FinancialEvent, int, QQueryOperations> idProperty() {
    return QueryBuilder.apply(this, (query) {
      return query.addPropertyName(r'id');
    });
  }

  QueryBuilder<FinancialEvent, String?, QQueryOperations>
  accountLast4Property() {
    return QueryBuilder.apply(this, (query) {
      return query.addPropertyName(r'accountLast4');
    });
  }

  QueryBuilder<FinancialEvent, double, QQueryOperations> amountProperty() {
    return QueryBuilder.apply(this, (query) {
      return query.addPropertyName(r'amount');
    });
  }

  QueryBuilder<FinancialEvent, String, QQueryOperations> categoryProperty() {
    return QueryBuilder.apply(this, (query) {
      return query.addPropertyName(r'category');
    });
  }

  QueryBuilder<FinancialEvent, String, QQueryOperations> confidenceProperty() {
    return QueryBuilder.apply(this, (query) {
      return query.addPropertyName(r'confidence');
    });
  }

  QueryBuilder<FinancialEvent, String?, QQueryOperations>
  contactNameProperty() {
    return QueryBuilder.apply(this, (query) {
      return query.addPropertyName(r'contactName');
    });
  }

  QueryBuilder<FinancialEvent, String, QQueryOperations> currencyProperty() {
    return QueryBuilder.apply(this, (query) {
      return query.addPropertyName(r'currency');
    });
  }

  QueryBuilder<FinancialEvent, int?, QQueryOperations>
  destinationAccountIdProperty() {
    return QueryBuilder.apply(this, (query) {
      return query.addPropertyName(r'destinationAccountId');
    });
  }

  QueryBuilder<FinancialEvent, String, QQueryOperations> emojiProperty() {
    return QueryBuilder.apply(this, (query) {
      return query.addPropertyName(r'emoji');
    });
  }

  QueryBuilder<FinancialEvent, double?, QQueryOperations>
  foreignAmountProperty() {
    return QueryBuilder.apply(this, (query) {
      return query.addPropertyName(r'foreignAmount');
    });
  }

  QueryBuilder<FinancialEvent, String?, QQueryOperations>
  foreignCurrencyProperty() {
    return QueryBuilder.apply(this, (query) {
      return query.addPropertyName(r'foreignCurrency');
    });
  }

  QueryBuilder<FinancialEvent, bool, QQueryOperations> isRecurringProperty() {
    return QueryBuilder.apply(this, (query) {
      return query.addPropertyName(r'isRecurring');
    });
  }

  QueryBuilder<FinancialEvent, bool, QQueryOperations>
  isSelfTransferProperty() {
    return QueryBuilder.apply(this, (query) {
      return query.addPropertyName(r'isSelfTransfer');
    });
  }

  QueryBuilder<FinancialEvent, String, QQueryOperations>
  merchantOrEntityProperty() {
    return QueryBuilder.apply(this, (query) {
      return query.addPropertyName(r'merchantOrEntity');
    });
  }

  QueryBuilder<FinancialEvent, bool, QQueryOperations> needsReviewProperty() {
    return QueryBuilder.apply(this, (query) {
      return query.addPropertyName(r'needsReview');
    });
  }

  QueryBuilder<FinancialEvent, String, QQueryOperations> notesProperty() {
    return QueryBuilder.apply(this, (query) {
      return query.addPropertyName(r'notes');
    });
  }

  QueryBuilder<FinancialEvent, bool, QQueryOperations> payeeEditedProperty() {
    return QueryBuilder.apply(this, (query) {
      return query.addPropertyName(r'payeeEdited');
    });
  }

  QueryBuilder<FinancialEvent, int?, QQueryOperations>
  plannedPaymentIdProperty() {
    return QueryBuilder.apply(this, (query) {
      return query.addPropertyName(r'plannedPaymentId');
    });
  }

  QueryBuilder<FinancialEvent, String, QQueryOperations> rawHashProperty() {
    return QueryBuilder.apply(this, (query) {
      return query.addPropertyName(r'rawHash');
    });
  }

  QueryBuilder<FinancialEvent, int?, QQueryOperations>
  rawTransactionIdProperty() {
    return QueryBuilder.apply(this, (query) {
      return query.addPropertyName(r'rawTransactionId');
    });
  }

  QueryBuilder<FinancialEvent, String?, QQueryOperations>
  referenceNumberProperty() {
    return QueryBuilder.apply(this, (query) {
      return query.addPropertyName(r'referenceNumber');
    });
  }

  QueryBuilder<FinancialEvent, String, QQueryOperations> sourceProperty() {
    return QueryBuilder.apply(this, (query) {
      return query.addPropertyName(r'source');
    });
  }

  QueryBuilder<FinancialEvent, int?, QQueryOperations>
  sourceAccountIdProperty() {
    return QueryBuilder.apply(this, (query) {
      return query.addPropertyName(r'sourceAccountId');
    });
  }

  QueryBuilder<FinancialEvent, DateTime, QQueryOperations> timestampProperty() {
    return QueryBuilder.apply(this, (query) {
      return query.addPropertyName(r'timestamp');
    });
  }

  QueryBuilder<FinancialEvent, FinancialEventType, QQueryOperations>
  typeProperty() {
    return QueryBuilder.apply(this, (query) {
      return query.addPropertyName(r'type');
    });
  }

  QueryBuilder<FinancialEvent, String?, QQueryOperations> utrRrnProperty() {
    return QueryBuilder.apply(this, (query) {
      return query.addPropertyName(r'utrRrn');
    });
  }

  QueryBuilder<FinancialEvent, String, QQueryOperations>
  vpaOrMerchantProperty() {
    return QueryBuilder.apply(this, (query) {
      return query.addPropertyName(r'vpaOrMerchant');
    });
  }
}
