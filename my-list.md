# MyList Format

A MyList is a hierarchical list of objects defined by multiple types.
A MyList file is a structured file format, JSON or YAML, following a specific content structure for expected semantics.

This document uses YAML for all examples and explanations.
MyList files in other syntax, e.g. JSON, are to be structured accordingly.


## Root Array

A MyList file is a single file.
If a syntax allows for multiple "files" or "streams" within one storage file (like in YAML), restrict yourself to a single file.

The root object of the file is of type `array` of [`item`](#item-fields)s.

Optionally, the root array might contain one [Meta Data object](#mylist-meta-data).


## Item Fields

Each item is an object structure with arbitrary fields.
All fields are optional.

The field name `_meta` is reserved of the [list meta data object](#mylist-meta-data) and **must not be used** in normal items.

The field named `box` carries special meaning for constructing hierarcy.
See the [details on `Box`](#box) for more information.

Every field value is either a scalar value or an array or scalar values, with the only exception of the field named `box`.

Regardless of their syntactical representation, all scalar values are to be interpreted like strings as they appear in the file.
For example:
a scalar number value of `1.0` and a scalar integer value of `1` will be considered of non-equal value.
Similarly, the values of `01.06.2021` and `1.6.2021` are not equal.


## Box

An item can contain a field named `box`.

The value of this field is an `array` of `item`s.

This constructs a logical hierarchy.
All items within the box field of an item are logically _included in_ or _part of_ that item.


## MyList Meta Data

The root collect can include an object holding meta data for the whole list.
While this object can be anywhere within the root array, it is strongly recommended to have it as first object in the root array.

This object has only a single field named `_meta`.

The value of that field is an object with additional fields, describing global attributes of the whole file.
All fields are optional.

The field `title` holds a human-readable title of the whole file.

The field `description` holds a human-readable description of the files contents or purpose.

The field `primary` defines the field name of `item`s that should be used when displaying the list of items in a minimal view.
If no primary field is defined, the field that is first in most `item`s is assumed to be the primary field.

Other fields within the `_meta` object are not restricted to only scalar values and arrays of scalar values.


## Example

```yaml
- _meta:
    title: Some Stuff by Tolkien
    primary: title
- title: The Hobbit
  date: 1937
  wikipedia: https://en.wikipedia.org/wiki/The_Hobbit
  genre:
  - High fantasy
  - Chidren's fantasy
- title: Farmer Giles of Ham
  date: 1949
  desc: "comic medieval fable written by J. R. R. Tolkien in 1937 and published in 1949"
- title: The Lord of the Rings
  genre:
  - High fantasy
  - Adventure
  box:
  - title: The Fellowship of the Ring
    date: 1954
    box:
    - title: "Book I: The Ring Sets Out"
    - title: "Book II: The Ring Goes South"
  - title: The Two Towers
    date: "1954"
    box:
    - title: "Book III: The Treason of Isengard"
    - title: "Book IV: The Ring Goes East"
  - title: The Return of the King
    date: 1955
    box:
    - title: "Book V: The War of the Ring"
    - title: "Book VI: The End of the Third Age"
- title: Tree and Leaf
  date: 1964
  genre: Essay
  desc: "... anthology of works by ..."
- title: Smith of Wootton Major
  date: 1967
```

This example should a couple of concepts of a MyList file:

- All fields are optional.
  In theory, even the `title` field could be omitted.
  The respective `item` might, for example, only act as a grouping of `box`ed sub-`item`s.
- `box`es can be nested.
- `_meta` data can be included.
- Note, that the `desc` fields seen in some of the `item`s has no special meaning.
  It is not related to the defined `description` field for use in the `_meta` object, which is not present in this example.
- All scalar values are interpreted as if they were strings.
  In this example, the dates of "The Lord of the Rings" / "The Fellowship of the Ring" `date: 1954` and "The Lord of the Rings" / "The Two Towers" `date: "1954"` are _equal_ in value.
- String scalar values in quotes are a syntactic detail of the YAML format.
  The enclosing quotes are not part of the value.
- The field `genre` holds either a single scalar value or an array of multiple string values, and might be omitted altogether.
  For example, the `genre` of "The Lord of the Rings" is also applied to all `item`s `box`ed within.
  If one of those nested items were to have a `genre` field of their own, the values might be combined or overwritten.
  This behavior should be configurable in an application handling the file.
