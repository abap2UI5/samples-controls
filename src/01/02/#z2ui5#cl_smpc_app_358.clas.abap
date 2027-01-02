" @keywords table sap.ui.table odata2 overflowtoolbar title busyindicator column label text currency
" @summary Shows an example how an OData metadata driven table creation can look like.
" @origin sap.ui.table.sample.OData2 - https://sdk.openui5.org/entity/sap.ui.table.Table/sample/sap.ui.table.sample.OData2 (evidence: live 2026-11-15 - part of a collective run; code changed since)
CLASS /z2ui5/cl_smpc_app_358 DEFINITION PUBLIC.

  PUBLIC SECTION.
    INTERFACES /z2ui5/if_app.

    TYPES:
      BEGIN OF ty_s_product,
        productid           TYPE string,
        typecode            TYPE string,
        category            TYPE string,
        name                TYPE string,
        namelanguage        TYPE string,
        description         TYPE string,
        descriptionlanguage TYPE string,
        supplierid          TYPE string,
        suppliername        TYPE string,
        taxtarifcode        TYPE i,
        measureunit         TYPE string,
        weightmeasure       TYPE string,
        weightunit          TYPE string,
        currencycode        TYPE string,
        price               TYPE string,
        width               TYPE string,
        depth               TYPE string,
        height              TYPE string,
        dimunit             TYPE string,
        createdat           TYPE string,
        changedat           TYPE string,
      END OF ty_s_product.
    DATA t_products TYPE STANDARD TABLE OF ty_s_product WITH DEFAULT KEY.

  PROTECTED SECTION.
    DATA client TYPE REF TO /z2ui5/if_client.

    METHODS view_display.
    METHODS model_init.

  PRIVATE SECTION.
ENDCLASS.


CLASS /z2ui5/cl_smpc_app_358 IMPLEMENTATION.

  METHOD /z2ui5/if_app~main.

    me->client = client.
    IF client->check_on_init( ) IS NOT INITIAL.
      model_init( ).
      view_display( ).
    ELSEIF client->check_on_navigated( ) IS NOT INITIAL.
      view_display( ).
    ENDIF.

  ENDMETHOD.


  METHOD view_display.

    DATA view TYPE REF TO /z2ui5/cl_ui5_view_builder.
    view = /z2ui5/cl_ui5_view_builder=>factory( ).

    " the metadata-driven table. The original binds the columns aggregation to
    " the OData METAMODEL and builds each Column in a JS factory; a control
    " factory is not expressible in abap2UI5 - and it does not have to be,
    " because the decision it makes belongs in the backend anyway. The
    " twenty-one columns are therefore written out here exactly as the factory
    " would produce them from the sample's metadata.xml: visible unless
    " sap:visible="false" or a unit-of-measure / currency-code semantic, the
    " width from maxLength (>50 -> 15rem, >9 -> 10rem, else 5rem),
    " sortProperty / filterProperty only where the metadata allows it, End
    " alignment for the Edm.Decimal columns, the sap:label as the header text,
    " and a u:Currency template for the one property whose sap:unit carries the
    " currency-code semantic (Price / CurrencyCode).
    view->ele( n = `View` ns = `mvc`
        )->a( n = `xmlns`      v = `sap.ui.table`
        )->a( n = `xmlns:mvc`  v = `sap.ui.core.mvc`
        )->a( n = `xmlns:u`    v = `sap.ui.unified`
        )->a( n = `xmlns:core` v = `sap.ui.core`
        )->a( n = `xmlns:m`    v = `sap.m`
        )->a( n = `height`     v = `100%`

        )->ele( n = `Page` ns = `m`
            )->a( n = `showHeader`      v = `false`
            )->a( n = `enableScrolling` v = `false`
            )->a( n = `class`           v = `sapUiContentPadding`

            )->ele( n = `content` ns = `m`
                )->ele( `Table`
                    )->a( n = `id`                  v = `table`
                    )->a( n = `selectionMode`       v = `MultiToggle`
                    )->a( n = `enableSelectAll`     v = `false`
                    )->a( n = `rows`                v = client->_bind( t_products )
                    )->a( n = `threshold`           v = `15`
                    )->a( n = `enableBusyIndicator` v = `true`
                    )->a( n = `ariaLabelledBy`      v = `title`

                    )->ele( `extension`
                        )->ele( n = `OverflowToolbar` ns = `m`
                            )->a( n = `style` v = `Clear`

                            )->tag( n = `Title` ns = `m`
                                )->a( n = `id`   v = `title`
                                )->a( n = `text` v = `Products`

                        )->end(
                    )->end(
                    )->ele( `noData`
                        )->tag( n = `BusyIndicator` ns = `m`
                            )->a( n = `class` v = `sapUiMediumMargin`

                    )->end(
                    )->ele( `columns`
                        )->ele( `Column`
                            )->a( n = `visible` v = `true`
                            )->a( n = `width`   v = `10rem`

                            )->tag( n = `Label` ns = `m`
                                )->a( n = `text` v = `Product ID`

                            )->ele( `template`
                                )->tag( n = `Text` ns = `m`
                                    )->a( n = `text`     v = `{PRODUCTID}`
                                    )->a( n = `wrapping` v = `false`

                            )->end(
                        )->end(
                        )->ele( `Column`
                            )->a( n = `visible` v = `true`
                            )->a( n = `width`   v = `5rem`

                            )->tag( n = `Label` ns = `m`
                                )->a( n = `text` v = `Prod. Type Code`

                            )->ele( `template`
                                )->tag( n = `Text` ns = `m`
                                    )->a( n = `text`     v = `{TYPECODE}`
                                    )->a( n = `wrapping` v = `false`

                            )->end(
                        )->end(
                        )->ele( `Column`
                            )->a( n = `visible`        v = `true`
                            )->a( n = `sortProperty`   v = `CATEGORY`
                            )->a( n = `filterProperty` v = `CATEGORY`
                            )->a( n = `width`          v = `10rem`

                            )->tag( n = `Label` ns = `m`
                                )->a( n = `text` v = `Category`

                            )->ele( `template`
                                )->tag( n = `Text` ns = `m`
                                    )->a( n = `text`     v = `{CATEGORY}`
                                    )->a( n = `wrapping` v = `false`

                            )->end(
                        )->end(
                        )->ele( `Column`
                            )->a( n = `visible`        v = `true`
                            )->a( n = `sortProperty`   v = `NAME`
                            )->a( n = `filterProperty` v = `NAME`
                            )->a( n = `width`          v = `15rem`

                            )->tag( n = `Label` ns = `m`
                                )->a( n = `text` v = `Product Name`

                            )->ele( `template`
                                )->tag( n = `Text` ns = `m`
                                    )->a( n = `text`     v = `{NAME}`
                                    )->a( n = `wrapping` v = `false`

                            )->end(
                        )->end(
                        )->ele( `Column`
                            )->a( n = `visible` v = `false`
                            )->a( n = `width`   v = `5rem`

                            )->tag( n = `Label` ns = `m`
                                )->a( n = `text` v = `Language`

                            )->ele( `template`
                                )->tag( n = `Text` ns = `m`
                                    )->a( n = `text`     v = `{NAMELANGUAGE}`
                                    )->a( n = `wrapping` v = `false`

                            )->end(
                        )->end(
                        )->ele( `Column`
                            )->a( n = `visible` v = `true`
                            )->a( n = `width`   v = `15rem`

                            )->tag( n = `Label` ns = `m`
                                )->a( n = `text` v = `Prod.Descrip.`

                            )->ele( `template`
                                )->tag( n = `Text` ns = `m`
                                    )->a( n = `text`     v = `{DESCRIPTION}`
                                    )->a( n = `wrapping` v = `false`

                            )->end(
                        )->end(
                        )->ele( `Column`
                            )->a( n = `visible` v = `false`
                            )->a( n = `width`   v = `5rem`

                            )->tag( n = `Label` ns = `m`
                                )->a( n = `text` v = `Language`

                            )->ele( `template`
                                )->tag( n = `Text` ns = `m`
                                    )->a( n = `text`     v = `{DESCRIPTIONLANGUAGE}`
                                    )->a( n = `wrapping` v = `false`

                            )->end(
                        )->end(
                        )->ele( `Column`
                            )->a( n = `visible` v = `true`
                            )->a( n = `width`   v = `10rem`

                            )->tag( n = `Label` ns = `m`
                                )->a( n = `text` v = `Supplier ID`

                            )->ele( `template`
                                )->tag( n = `Text` ns = `m`
                                    )->a( n = `text`     v = `{SUPPLIERID}`
                                    )->a( n = `wrapping` v = `false`

                            )->end(
                        )->end(
                        )->ele( `Column`
                            )->a( n = `visible` v = `true`
                            )->a( n = `width`   v = `15rem`

                            )->tag( n = `Label` ns = `m`
                                )->a( n = `text` v = `Supplier Company Name`

                            )->ele( `template`
                                )->tag( n = `Text` ns = `m`
                                    )->a( n = `text`     v = `{SUPPLIERNAME}`
                                    )->a( n = `wrapping` v = `false`

                            )->end(
                        )->end(
                        )->ele( `Column`
                            )->a( n = `visible` v = `false`
                            )->a( n = `width`   v = `10rem`

                            )->tag( n = `Label` ns = `m`
                                )->a( n = `text` v = `Prod. Tax Code`

                            )->ele( `template`
                                )->tag( n = `Text` ns = `m`
                                    )->a( n = `text`     v = `{TAXTARIFCODE}`
                                    )->a( n = `wrapping` v = `false`

                            )->end(
                        )->end(
                        )->ele( `Column`
                            )->a( n = `visible` v = `false`
                            )->a( n = `width`   v = `5rem`

                            )->tag( n = `Label` ns = `m`
                                )->a( n = `text` v = `Qty. Unit`

                            )->ele( `template`
                                )->tag( n = `Text` ns = `m`
                                    )->a( n = `text`     v = `{MEASUREUNIT}`
                                    )->a( n = `wrapping` v = `false`

                            )->end(
                        )->end(
                        )->ele( `Column`
                            )->a( n = `visible` v = `false`
                            )->a( n = `width`   v = `10rem`
                            )->a( n = `hAlign`  v = `End`

                            )->tag( n = `Label` ns = `m`
                                )->a( n = `text` v = `Wt. Measure`

                            )->ele( `template`
                                )->tag( n = `Text` ns = `m`
                                    )->a( n = `text`     v = `{WEIGHTMEASURE}`
                                    )->a( n = `wrapping` v = `false`

                            )->end(
                        )->end(
                        )->ele( `Column`
                            )->a( n = `visible` v = `false`
                            )->a( n = `width`   v = `5rem`

                            )->tag( n = `Label` ns = `m`
                                )->a( n = `text` v = `Qty. Unit`

                            )->ele( `template`
                                )->tag( n = `Text` ns = `m`
                                    )->a( n = `text`     v = `{WEIGHTUNIT}`
                                    )->a( n = `wrapping` v = `false`

                            )->end(
                        )->end(
                        )->ele( `Column`
                            )->a( n = `visible` v = `false`
                            )->a( n = `width`   v = `5rem`

                            )->tag( n = `Label` ns = `m`
                                )->a( n = `text` v = `Currency`

                            )->ele( `template`
                                )->tag( n = `Text` ns = `m`
                                    )->a( n = `text`     v = `{CURRENCYCODE}`
                                    )->a( n = `wrapping` v = `false`

                            )->end(
                        )->end(
                        )->ele( `Column`
                            )->a( n = `visible` v = `true`
                            )->a( n = `width`   v = `10rem`
                            )->a( n = `hAlign`  v = `End`

                            )->tag( n = `Label` ns = `m`
                                )->a( n = `text` v = `Unit Price`

                            )->ele( `template`
                                )->tag( n = `Currency` ns = `u`
                                    )->a( n = `value`    v = |\{ path: 'PRICE', type: 'sap.ui.model.type.String' \}|
                                    )->a( n = `currency` v = `{CURRENCYCODE}`

                            )->end(
                        )->end(
                        )->ele( `Column`
                            )->a( n = `visible` v = `false`
                            )->a( n = `width`   v = `10rem`
                            )->a( n = `hAlign`  v = `End`

                            )->tag( n = `Label` ns = `m`
                                )->a( n = `text` v = `Dimensions`

                            )->ele( `template`
                                )->tag( n = `Text` ns = `m`
                                    )->a( n = `text`     v = `{WIDTH}`
                                    )->a( n = `wrapping` v = `false`

                            )->end(
                        )->end(
                        )->ele( `Column`
                            )->a( n = `visible` v = `false`
                            )->a( n = `width`   v = `10rem`
                            )->a( n = `hAlign`  v = `End`

                            )->tag( n = `Label` ns = `m`
                                )->a( n = `text` v = `Dimensions`

                            )->ele( `template`
                                )->tag( n = `Text` ns = `m`
                                    )->a( n = `text`     v = `{DEPTH}`
                                    )->a( n = `wrapping` v = `false`

                            )->end(
                        )->end(
                        )->ele( `Column`
                            )->a( n = `visible` v = `false`
                            )->a( n = `width`   v = `10rem`
                            )->a( n = `hAlign`  v = `End`

                            )->tag( n = `Label` ns = `m`
                                )->a( n = `text` v = `Dimensions`

                            )->ele( `template`
                                )->tag( n = `Text` ns = `m`
                                    )->a( n = `text`     v = `{HEIGHT}`
                                    )->a( n = `wrapping` v = `false`

                            )->end(
                        )->end(
                        )->ele( `Column`
                            )->a( n = `visible` v = `false`
                            )->a( n = `width`   v = `5rem`

                            )->tag( n = `Label` ns = `m`
                                )->a( n = `text` v = `Dim. Unit`

                            )->ele( `template`
                                )->tag( n = `Text` ns = `m`
                                    )->a( n = `text`     v = `{DIMUNIT}`
                                    )->a( n = `wrapping` v = `false`

                            )->end(
                        )->end(
                        )->ele( `Column`
                            )->a( n = `visible` v = `false`
                            )->a( n = `width`   v = `10rem`

                            )->tag( n = `Label` ns = `m`
                                )->a( n = `text` v = `Time Stamp`

                            )->ele( `template`
                                )->tag( n = `Text` ns = `m`
                                    )->a( n = `text`     v = `{CREATEDAT}`
                                    )->a( n = `wrapping` v = `false`

                            )->end(
                        )->end(
                        )->ele( `Column`
                            )->a( n = `visible` v = `false`
                            )->a( n = `width`   v = `10rem`

                            )->tag( n = `Label` ns = `m`
                                )->a( n = `text` v = `Time Stamp`

                            )->ele( `template`
                                )->tag( n = `Text` ns = `m`
                                    )->a( n = `text`     v = `{CHANGEDAT}`
                                    )->a( n = `wrapping` v = `false`

                            )->end(
                        )->end(
                    )->end( ).

    client->view_display( view->stringify( ) ).

  ENDMETHOD.


  METHOD model_init.

    " the OData ProductSet the sample serves from a MockServer, inlined in full
    " (all 115 rows of ProductSet.json, every property the metadata declares -
    " the metadata-driven columns render all of them)
    DATA temp1 LIKE t_products.
    DATA temp2 LIKE LINE OF temp1.
    DATA temp3 LIKE t_products.
    DATA temp4 LIKE LINE OF temp3.
    DATA temp5 LIKE t_products.
    DATA temp6 LIKE LINE OF temp5.
    DATA temp7 LIKE t_products.
    DATA temp8 LIKE LINE OF temp7.
    CLEAR temp1.
    temp2-productid = `AD-1000`.
    temp2-typecode = `AD`.
    temp2-category = `Computer system accessories`.
    temp2-name = `Flyer`.
    temp2-namelanguage = `E`.
    temp2-description = `Flyer for our product palette`.
    temp2-descriptionlanguage = `E`.
    temp2-supplierid = `0100000015`.
    temp2-suppliername = `Robert Brown Entertainment`.
    temp2-taxtarifcode = 1.
    temp2-measureunit = `EA`.
    temp2-weightmeasure = `0.01`.
    temp2-weightunit = `KG`.
    temp2-currencycode = `CAD`.
    temp2-price = `0.0`.
    temp2-width = `0.46`.
    temp2-depth = `0.3`.
    temp2-height = `0.03`.
    temp2-dimunit = `M`.
    temp2-createdat = `/Date(1414583899000)/`.
    temp2-changedat = `/Date(1414583899000)/`.
    INSERT temp2 INTO TABLE temp1.
    temp2-productid = `HT-1000`.
    temp2-typecode = `PR`.
    temp2-category = `Notebooks`.
    temp2-name = `Notebook Basic 15`.
    temp2-namelanguage = `E`.
    temp2-description = `Notebook Basic 15 with 2,80 GHz quad core, 15" LCD, 4 GB DDR3 RAM, 500 GB Hard Disc, Windows 8 Pro`.
    temp2-descriptionlanguage = `E`.
    temp2-supplierid = `0100000000`.
    temp2-suppliername = `SAP`.
    temp2-taxtarifcode = 1.
    temp2-measureunit = `EA`.
    temp2-weightmeasure = `4.2`.
    temp2-weightunit = `KG`.
    temp2-currencycode = `EUR`.
    temp2-price = `956.0`.
    temp2-width = `0.3`.
    temp2-depth = `0.18`.
    temp2-height = `0.03`.
    temp2-dimunit = `M`.
    temp2-createdat = `/Date(1414583899000)/`.
    temp2-changedat = `/Date(1414583899000)/`.
    INSERT temp2 INTO TABLE temp1.
    temp2-productid = `HT-1001`.
    temp2-typecode = `PR`.
    temp2-category = `Notebooks`.
    temp2-name = `Notebook Basic 17`.
    temp2-namelanguage = `E`.
    temp2-description = `Notebook Basic 17 with 2,80 GHz quad core, 17" LCD, 4 GB DDR3 RAM, 500 GB Hard Disc, Windows 8 Pro`.
    temp2-descriptionlanguage = `E`.
    temp2-supplierid = `0100000001`.
    temp2-suppliername = `Becker Berlin`.
    temp2-taxtarifcode = 1.
    temp2-measureunit = `EA`.
    temp2-weightmeasure = `4.5`.
    temp2-weightunit = `KG`.
    temp2-currencycode = `EUR`.
    temp2-price = `1249.0`.
    temp2-width = `0.29`.
    temp2-depth = `0.17`.
    temp2-height = `0.03`.
    temp2-dimunit = `M`.
    temp2-createdat = `/Date(1414583899000)/`.
    temp2-changedat = `/Date(1414583899000)/`.
    INSERT temp2 INTO TABLE temp1.
    temp2-productid = `HT-1002`.
    temp2-typecode = `PR`.
    temp2-category = `Notebooks`.
    temp2-name = `Notebook Basic 18`.
    temp2-namelanguage = `E`.
    temp2-description = `Notebook Basic 18 with 2,80 GHz quad core, 18" LCD, 8 GB DDR3 RAM, 1000 GB Hard Disc, Windows 8 Pro`.
    temp2-descriptionlanguage = `E`.
    temp2-supplierid = `0100000002`.
    temp2-suppliername = `DelBont Industries`.
    temp2-taxtarifcode = 1.
    temp2-measureunit = `EA`.
    temp2-weightmeasure = `4.2`.
    temp2-weightunit = `KG`.
    temp2-currencycode = `USD`.
    temp2-price = `1570.0`.
    temp2-width = `0.28`.
    temp2-depth = `0.19`.
    temp2-height = `0.03`.
    temp2-dimunit = `M`.
    temp2-createdat = `/Date(1414583899000)/`.
    temp2-changedat = `/Date(1414583899000)/`.
    INSERT temp2 INTO TABLE temp1.
    temp2-productid = `HT-1003`.
    temp2-typecode = `PR`.
    temp2-category = `Notebooks`.
    temp2-name = `Notebook Basic 19`.
    temp2-namelanguage = `E`.
    temp2-description = `Notebook Basic 19 with 2,80 GHz quad core, 19" LCD, 8 GB DDR3 RAM, 1000 GB Hard Disc, Windows 8 Pro`.
    temp2-descriptionlanguage = `E`.
    temp2-supplierid = `0100000003`.
    temp2-suppliername = `Talpa`.
    temp2-taxtarifcode = 1.
    temp2-measureunit = `EA`.
    temp2-weightmeasure = `4.2`.
    temp2-weightunit = `KG`.
    temp2-currencycode = `EUR`.
    temp2-price = `1650.0`.
    temp2-width = `0.32`.
    temp2-depth = `0.21`.
    temp2-height = `0.04`.
    temp2-dimunit = `M`.
    temp2-createdat = `/Date(1414583899000)/`.
    temp2-changedat = `/Date(1414583899000)/`.
    INSERT temp2 INTO TABLE temp1.
    temp2-productid = `HT-1007`.
    temp2-typecode = `PR`.
    temp2-category = `PDAs/Organizers`.
    temp2-name = `ITelO Vault`.
    temp2-namelanguage = `E`.
    temp2-description = `Digital Organizer with State-of-the-Art Storage Encryption`.
    temp2-descriptionlanguage = `E`.
    temp2-supplierid = `0100000004`.
    temp2-suppliername = `Panorama Studios`.
    temp2-taxtarifcode = 1.
    temp2-measureunit = `EA`.
    temp2-weightmeasure = `0.2`.
    temp2-weightunit = `KG`.
    temp2-currencycode = `USD`.
    temp2-price = `299.0`.
    temp2-width = `0.32`.
    temp2-depth = `0.22`.
    temp2-height = `0.03`.
    temp2-dimunit = `M`.
    temp2-createdat = `/Date(1414583899000)/`.
    temp2-changedat = `/Date(1414583899000)/`.
    INSERT temp2 INTO TABLE temp1.
    temp2-productid = `HT-1010`.
    temp2-typecode = `PR`.
    temp2-category = `Notebooks`.
    temp2-name = `Notebook Professional 15`.
    temp2-namelanguage = `E`.
    temp2-description = `Notebook Professional 15 with 2,80 GHz quad core, 15" Multitouch LCD, 8 GB DDR3 RAM, 500 GB SSD - DVD-Writer (DVD-R/+R/-RW/-RAM),Windows 8 Pro`.
    temp2-descriptionlanguage = `E`.
    temp2-supplierid = `0100000005`.
    temp2-suppliername = `TECUM`.
    temp2-taxtarifcode = 1.
    temp2-measureunit = `EA`.
    temp2-weightmeasure = `4.3`.
    temp2-weightunit = `KG`.
    temp2-currencycode = `EUR`.
    temp2-price = `1999.0`.
    temp2-width = `0.33`.
    temp2-depth = `0.2`.
    temp2-height = `0.03`.
    temp2-dimunit = `M`.
    temp2-createdat = `/Date(1414583899000)/`.
    temp2-changedat = `/Date(1414583899000)/`.
    INSERT temp2 INTO TABLE temp1.
    temp2-productid = `HT-1011`.
    temp2-typecode = `PR`.
    temp2-category = `Notebooks`.
    temp2-name = `Notebook Professional 17`.
    temp2-namelanguage = `E`.
    temp2-description = `Notebook Professional 17 with 2,80 GHz quad core, 17" Multitouch LCD, 8 GB DDR3 RAM, 500 GB SSD - DVD-Writer (DVD-R/+R/-RW/-RAM),Windows 8 Pro`.
    temp2-descriptionlanguage = `E`.
    temp2-supplierid = `0100000006`.
    temp2-suppliername = `Asia High tech`.
    temp2-taxtarifcode = 1.
    temp2-measureunit = `EA`.
    temp2-weightmeasure = `4.1`.
    temp2-weightunit = `KG`.
    temp2-currencycode = `JPY`.
    temp2-price = `2299.0`.
    temp2-width = `0.33`.
    temp2-depth = `0.23`.
    temp2-height = `0.02`.
    temp2-dimunit = `M`.
    temp2-createdat = `/Date(1414583899000)/`.
    temp2-changedat = `/Date(1414583899000)/`.
    INSERT temp2 INTO TABLE temp1.
    temp2-productid = `HT-1020`.
    temp2-typecode = `PR`.
    temp2-category = `PDAs/Organizers`.
    temp2-name = `ITelO Vault Net`.
    temp2-namelanguage = `E`.
    temp2-description = `Digital Organizer with State-of-the-Art Encryption for Storage and Network Communications`.
    temp2-descriptionlanguage = `E`.
    temp2-supplierid = `0100000007`.
    temp2-suppliername = `Laurent`.
    temp2-taxtarifcode = 1.
    temp2-measureunit = `EA`.
    temp2-weightmeasure = `0.16`.
    temp2-weightunit = `KG`.
    temp2-currencycode = `EUR`.
    temp2-price = `459.0`.
    temp2-width = `0.1`.
    temp2-depth = `0.02`.
    temp2-height = `0.17`.
    temp2-dimunit = `M`.
    temp2-createdat = `/Date(1414583899000)/`.
    temp2-changedat = `/Date(1414583899000)/`.
    INSERT temp2 INTO TABLE temp1.
    temp2-productid = `HT-1021`.
    temp2-typecode = `PR`.
    temp2-category = `PDAs/Organizers`.
    temp2-name = `ITelO Vault SAT`.
    temp2-namelanguage = `E`.
    temp2-description = `Digital Organizer with State-of-the-Art Encryption for Storage and Secure Stellite Link`.
    temp2-descriptionlanguage = `E`.
    temp2-supplierid = `0100000008`.
    temp2-suppliername = `AVANTEL`.
    temp2-taxtarifcode = 1.
    temp2-measureunit = `EA`.
    temp2-weightmeasure = `0.18`.
    temp2-weightunit = `KG`.
    temp2-currencycode = `MXN`.
    temp2-price = `149.0`.
    temp2-width = `0.11`.
    temp2-depth = `0.02`.
    temp2-height = `0.18`.
    temp2-dimunit = `M`.
    temp2-createdat = `/Date(1414583899000)/`.
    temp2-changedat = `/Date(1414583899000)/`.
    INSERT temp2 INTO TABLE temp1.
    temp2-productid = `HT-1022`.
    temp2-typecode = `PR`.
    temp2-category = `PDAs/Organizers`.
    temp2-name = `Comfort Easy`.
    temp2-namelanguage = `E`.
    temp2-description = `32 GB Digital Assitant with high-resolution color screen`.
    temp2-descriptionlanguage = `E`.
    temp2-supplierid = `0100000009`.
    temp2-suppliername = `Telecomunicaciones Star`.
    temp2-taxtarifcode = 1.
    temp2-measureunit = `EA`.
    temp2-weightmeasure = `0.2`.
    temp2-weightunit = `KG`.
    temp2-currencycode = `ARS`.
    temp2-price = `1679.0`.
    temp2-width = `0.84`.
    temp2-depth = `0.02`.
    temp2-height = `0.14`.
    temp2-dimunit = `M`.
    temp2-createdat = `/Date(1414583899000)/`.
    temp2-changedat = `/Date(1414583899000)/`.
    INSERT temp2 INTO TABLE temp1.
    temp2-productid = `HT-1023`.
    temp2-typecode = `PR`.
    temp2-category = `PDAs/Organizers`.
    temp2-name = `Comfort Senior`.
    temp2-namelanguage = `E`.
    temp2-description = `64 GB Digital Assitant with high-resolution color screen and synthesized voice output`.
    temp2-descriptionlanguage = `E`.
    temp2-supplierid = `0100000010`.
    temp2-suppliername = `Pear Computing Services`.
    temp2-taxtarifcode = 1.
    temp2-measureunit = `EA`.
    temp2-weightmeasure = `0.8`.
    temp2-weightunit = `KG`.
    temp2-currencycode = `USD`.
    temp2-price = `512.0`.
    temp2-width = `0.8`.
    temp2-depth = `0.02`.
    temp2-height = `0.13`.
    temp2-dimunit = `M`.
    temp2-createdat = `/Date(1414583899000)/`.
    temp2-changedat = `/Date(1414583899000)/`.
    INSERT temp2 INTO TABLE temp1.
    temp2-productid = `HT-1030`.
    temp2-typecode = `PR`.
    temp2-category = `Flat screens`.
    temp2-name = `Ergo Screen E-I`.
    temp2-namelanguage = `E`.
    temp2-description = `Optimum Hi-Resolution max. 1920 x 1080 @ 85Hz, Dot Pitch: 0.27mm`.
    temp2-descriptionlanguage = `E`.
    temp2-supplierid = `0100000011`.
    temp2-suppliername = `Alpine Systems`.
    temp2-taxtarifcode = 1.
    temp2-measureunit = `EA`.
    temp2-weightmeasure = `21.0`.
    temp2-weightunit = `KG`.
    temp2-currencycode = `EUR`.
    temp2-price = `230.0`.
    temp2-width = `0.37`.
    temp2-depth = `0.12`.
    temp2-height = `0.36`.
    temp2-dimunit = `M`.
    temp2-createdat = `/Date(1414583899000)/`.
    temp2-changedat = `/Date(1414583899000)/`.
    INSERT temp2 INTO TABLE temp1.
    temp2-productid = `HT-1031`.
    temp2-typecode = `PR`.
    temp2-category = `Flat screens`.
    temp2-name = `Ergo Screen E-II`.
    temp2-namelanguage = `E`.
    temp2-description = `Optimum Hi-Resolution max. 1920 x 1200 @ 85Hz, Dot Pitch: 0.26mm`.
    temp2-descriptionlanguage = `E`.
    temp2-supplierid = `0100000012`.
    temp2-suppliername = `New Line Design`.
    temp2-taxtarifcode = 1.
    temp2-measureunit = `EA`.
    temp2-weightmeasure = `21.0`.
    temp2-weightunit = `KG`.
    temp2-currencycode = `GBP`.
    temp2-price = `285.0`.
    temp2-width = `0.41`.
    temp2-depth = `0.19`.
    temp2-height = `0.43`.
    temp2-dimunit = `M`.
    temp2-createdat = `/Date(1414583899000)/`.
    temp2-changedat = `/Date(1414583899000)/`.
    INSERT temp2 INTO TABLE temp1.
    temp2-productid = `HT-1032`.
    temp2-typecode = `PR`.
    temp2-category = `Flat screens`.
    temp2-name = `Ergo Screen E-III`.
    temp2-namelanguage = `E`.
    temp2-description = `Optimum Hi-Resolution max. 2560 x 1440 @ 85Hz, Dot Pitch: 0.25mm`.
    temp2-descriptionlanguage = `E`.
    temp2-supplierid = `0100000013`.
    temp2-suppliername = `HEPA Tec`.
    temp2-taxtarifcode = 1.
    temp2-measureunit = `EA`.
    temp2-weightmeasure = `21.0`.
    temp2-weightunit = `KG`.
    temp2-currencycode = `EUR`.
    temp2-price = `345.0`.
    temp2-width = `0.41`.
    temp2-depth = `0.19`.
    temp2-height = `0.43`.
    temp2-dimunit = `M`.
    temp2-createdat = `/Date(1414583899000)/`.
    temp2-changedat = `/Date(1414583899000)/`.
    INSERT temp2 INTO TABLE temp1.
    temp2-productid = `HT-1035`.
    temp2-typecode = `PR`.
    temp2-category = `Flat screens`.
    temp2-name = `Flat Basic`.
    temp2-namelanguage = `E`.
    temp2-description = `Optimum Hi-Resolution max. 1600 x 1200 @ 85Hz, Dot Pitch: 0.24mm`.
    temp2-descriptionlanguage = `E`.
    temp2-supplierid = `0100000014`.
    temp2-suppliername = `Anav Ideon`.
    temp2-taxtarifcode = 1.
    temp2-measureunit = `EA`.
    temp2-weightmeasure = `14.0`.
    temp2-weightunit = `KG`.
    temp2-currencycode = `USD`.
    temp2-price = `399.0`.
    temp2-width = `0.39`.
    temp2-depth = `0.2`.
    temp2-height = `0.41`.
    temp2-dimunit = `M`.
    temp2-createdat = `/Date(1414583899000)/`.
    temp2-changedat = `/Date(1414583899000)/`.
    INSERT temp2 INTO TABLE temp1.
    temp2-productid = `HT-1036`.
    temp2-typecode = `PR`.
    temp2-category = `Flat screens`.
    temp2-name = `Flat Future`.
    temp2-namelanguage = `E`.
    temp2-description = `Optimum Hi-Resolution max. 2048 x 1080 @ 85Hz, Dot Pitch: 0.26mm`.
    temp2-descriptionlanguage = `E`.
    temp2-supplierid = `0100000015`.
    temp2-suppliername = `Robert Brown Entertainment`.
    temp2-taxtarifcode = 1.
    temp2-measureunit = `EA`.
    temp2-weightmeasure = `15.0`.
    temp2-weightunit = `KG`.
    temp2-currencycode = `CAD`.
    temp2-price = `430.0`.
    temp2-width = `0.45`.
    temp2-depth = `0.26`.
    temp2-height = `0.46`.
    temp2-dimunit = `M`.
    temp2-createdat = `/Date(1414583899000)/`.
    temp2-changedat = `/Date(1414583899000)/`.
    INSERT temp2 INTO TABLE temp1.
    temp2-productid = `HT-1037`.
    temp2-typecode = `PR`.
    temp2-category = `Flat screens`.
    temp2-name = `Flat XL`.
    temp2-namelanguage = `E`.
    temp2-description = `Optimum Hi-Resolution max. 2016 x 1512 @ 85Hz, Dot Pitch: 0.24mm`.
    temp2-descriptionlanguage = `E`.
    temp2-supplierid = `0100000016`.
    temp2-suppliername = `Mexican Oil Trading Company`.
    temp2-taxtarifcode = 1.
    temp2-measureunit = `EA`.
    temp2-weightmeasure = `17.0`.
    temp2-weightunit = `KG`.
    temp2-currencycode = `MXN`.
    temp2-price = `1230.0`.
    temp2-width = `0.55`.
    temp2-depth = `0.22`.
    temp2-height = `0.39`.
    temp2-dimunit = `M`.
    temp2-createdat = `/Date(1414583899000)/`.
    temp2-changedat = `/Date(1414583899000)/`.
    INSERT temp2 INTO TABLE temp1.
    temp2-productid = `HT-1040`.
    temp2-typecode = `PR`.
    temp2-category = `Laser printers`.
    temp2-name = `Laser Professional Eco`.
    temp2-namelanguage = `E`.
    temp2-description = `Print 2400 dpi image quality color documents at speeds of up to 32 ppm (color) or 36 ppm (monochrome), letter/A4. Powerful 500 MHz processor, 512MB of memory`.
    temp2-descriptionlanguage = `E`.
    temp2-supplierid = `0100000017`.
    temp2-suppliername = `Meliva`.
    temp2-taxtarifcode = 1.
    temp2-measureunit = `EA`.
    temp2-weightmeasure = `32.0`.
    temp2-weightunit = `KG`.
    temp2-currencycode = `EUR`.
    temp2-price = `830.0`.
    temp2-width = `0.51`.
    temp2-depth = `0.46`.
    temp2-height = `0.3`.
    temp2-dimunit = `M`.
    temp2-createdat = `/Date(1414583899000)/`.
    temp2-changedat = `/Date(1414583899000)/`.
    INSERT temp2 INTO TABLE temp1.
    temp2-productid = `HT-1041`.
    temp2-typecode = `PR`.
    temp2-category = `Laser printers`.
    temp2-name = `Laser Basic`.
    temp2-namelanguage = `E`.
    temp2-description = `Up to 22 ppm color or 24 ppm monochrome A4/letter, powerful 500 MHz processor and 128MB of memory`.
    temp2-descriptionlanguage = `E`.
    temp2-supplierid = `0100000018`.
    temp2-suppliername = `Compostela`.
    temp2-taxtarifcode = 1.
    temp2-measureunit = `EA`.
    temp2-weightmeasure = `23.0`.
    temp2-weightunit = `KG`.
    temp2-currencycode = `ARS`.
    temp2-price = `490.0`.
    temp2-width = `0.48`.
    temp2-depth = `0.42`.
    temp2-height = `0.26`.
    temp2-dimunit = `M`.
    temp2-createdat = `/Date(1414583899000)/`.
    temp2-changedat = `/Date(1414583899000)/`.
    INSERT temp2 INTO TABLE temp1.
    temp2-productid = `HT-1042`.
    temp2-typecode = `PR`.
    temp2-category = `Laser printers`.
    temp2-name = `Laser Allround`.
    temp2-namelanguage = `E`.
    temp2-description = `Print up to 25 ppm letter and 24 ppm A4 color or monochrome, with a first-page-out-time of less than 13 seconds for monochrome and less than 15 seconds for color`.
    temp2-descriptionlanguage = `E`.
    temp2-supplierid = `0100000019`.
    temp2-suppliername = `Pateu`.
    temp2-taxtarifcode = 1.
    temp2-measureunit = `EA`.
    temp2-weightmeasure = `17.0`.
    temp2-weightunit = `KG`.
    temp2-currencycode = `EUR`.
    temp2-price = `349.0`.
    temp2-width = `0.53`.
    temp2-depth = `0.5`.
    temp2-height = `0.65`.
    temp2-dimunit = `M`.
    temp2-createdat = `/Date(1414583899000)/`.
    temp2-changedat = `/Date(1414583899000)/`.
    INSERT temp2 INTO TABLE temp1.
    temp2-productid = `HT-1050`.
    temp2-typecode = `PR`.
    temp2-category = `Ink jet printers`.
    temp2-name = `Ultra Jet Super Color`.
    temp2-namelanguage = `E`.
    temp2-description = `4800 dpi x 1200 dpi - up to 35 ppm (mono) / up to 34 ppm (color) - capacity: 250 sheets - Hi-Speed USB, Ethernet`.
    temp2-descriptionlanguage = `E`.
    temp2-supplierid = `0100000020`.
    temp2-suppliername = `Russian Electronic Trading Company`.
    temp2-taxtarifcode = 1.
    temp2-measureunit = `EA`.
    temp2-weightmeasure = `3.0`.
    temp2-weightunit = `KG`.
    temp2-currencycode = `RUB`.
    temp2-price = `139.0`.
    temp2-width = `0.41`.
    temp2-depth = `0.41`.
    temp2-height = `0.28`.
    temp2-dimunit = `M`.
    temp2-createdat = `/Date(1414583899000)/`.
    temp2-changedat = `/Date(1414583899000)/`.
    INSERT temp2 INTO TABLE temp1.
    temp2-productid = `HT-1051`.
    temp2-typecode = `PR`.
    temp2-category = `Ink jet printers`.
    temp2-name = `Ultra Jet Mobile`.
    temp2-namelanguage = `E`.
    temp2-description = `1000 dpi x 1000 dpi - up to 35 ppm (mono) / up to 34 ppm (color) - capacity: 250 sheets - Hi-Speed USB - excellent dimensions for the small office`.
    temp2-descriptionlanguage = `E`.
    temp2-supplierid = `0100000021`.
    temp2-suppliername = `Florida Holiday Company`.
    temp2-taxtarifcode = 1.
    temp2-measureunit = `EA`.
    temp2-weightmeasure = `1.9`.
    temp2-weightunit = `KG`.
    temp2-currencycode = `USD`.
    temp2-price = `99.0`.
    temp2-width = `0.46`.
    temp2-depth = `0.32`.
    temp2-height = `0.25`.
    temp2-dimunit = `M`.
    temp2-createdat = `/Date(1414583899000)/`.
    temp2-changedat = `/Date(1414583899000)/`.
    INSERT temp2 INTO TABLE temp1.
    temp2-productid = `HT-1052`.
    temp2-typecode = `PR`.
    temp2-category = `Ink jet printers`.
    temp2-name = `Ultra Jet Super Highspeed`.
    temp2-namelanguage = `E`.
    temp2-description = `4800 dpi x 1200 dpi - up to 35 ppm (mono) / up to 34 ppm (color) - capacity: 250 sheets - Hi-Speed USB2.0, Ethernet`.
    temp2-descriptionlanguage = `E`.
    temp2-supplierid = `0100000022`.
    temp2-suppliername = `Quimica Madrilenos`.
    temp2-taxtarifcode = 1.
    temp2-measureunit = `EA`.
    temp2-weightmeasure = `18.0`.
    temp2-weightunit = `KG`.
    temp2-currencycode = `EUR`.
    temp2-price = `170.0`.
    temp2-width = `0.41`.
    temp2-depth = `0.41`.
    temp2-height = `0.28`.
    temp2-dimunit = `M`.
    temp2-createdat = `/Date(1414583899000)/`.
    temp2-changedat = `/Date(1414583899000)/`.
    INSERT temp2 INTO TABLE temp1.
    temp2-productid = `HT-1055`.
    temp2-typecode = `PR`.
    temp2-category = `Multifunction printers`.
    temp2-name = `Multi Print`.
    temp2-namelanguage = `E`.
    temp2-description = `1000 dpi x 1000 dpi - up to 16 ppm (mono) / up to 15 ppm (color)- capacity 80 sheets - scanner (216 x 297 mm, 1200dpi x 2400dpi)`.
    temp2-descriptionlanguage = `E`.
    temp2-supplierid = `0100000023`.
    temp2-suppliername = `Getränkegroßhandel Janssen`.
    temp2-taxtarifcode = 1.
    temp2-measureunit = `EA`.
    temp2-weightmeasure = `6.3`.
    temp2-weightunit = `KG`.
    temp2-currencycode = `EUR`.
    temp2-price = `99.0`.
    temp2-width = `0.55`.
    temp2-depth = `0.45`.
    temp2-height = `0.29`.
    temp2-dimunit = `M`.
    temp2-createdat = `/Date(1414583899000)/`.
    temp2-changedat = `/Date(1414583899000)/`.
    INSERT temp2 INTO TABLE temp1.
    temp2-productid = `HT-1056`.
    temp2-typecode = `PR`.
    temp2-category = `Multifunction printers`.
    temp2-name = `Multi Color`.
    temp2-namelanguage = `E`.
    temp2-description = `1200 dpi x 1200 dpi - up to 25 ppm (mono) / up to 24 ppm (color)- capacity 80 sheets - scanner (216 x 297 mm, 2400dpi x 4800dpi, high resolution)`.
    temp2-descriptionlanguage = `E`.
    temp2-supplierid = `0100000024`.
    temp2-suppliername = `JaTeCo`.
    temp2-taxtarifcode = 1.
    temp2-measureunit = `EA`.
    temp2-weightmeasure = `4.3`.
    temp2-weightunit = `KG`.
    temp2-currencycode = `JPY`.
    temp2-price = `119.0`.
    temp2-width = `0.51`.
    temp2-depth = `0.41`.
    temp2-height = `0.22`.
    temp2-dimunit = `M`.
    temp2-createdat = `/Date(1414583899000)/`.
    temp2-changedat = `/Date(1414583899000)/`.
    INSERT temp2 INTO TABLE temp1.
    temp2-productid = `HT-1060`.
    temp2-typecode = `PR`.
    temp2-category = `Mice`.
    temp2-name = `Cordless Mouse`.
    temp2-namelanguage = `E`.
    temp2-description = `Cordless Optical USB Mice, Laptop, Color: Black, Plug&Play`.
    temp2-descriptionlanguage = `E`.
    temp2-supplierid = `0100000025`.
    temp2-suppliername = `Tessile Casa Di Roma`.
    temp2-taxtarifcode = 1.
    temp2-measureunit = `EA`.
    temp2-weightmeasure = `0.09`.
    temp2-weightunit = `KG`.
    temp2-currencycode = `EUR`.
    temp2-price = `9.0`.
    temp2-width = `0.06`.
    temp2-depth = `0.15`.
    temp2-height = `0.04`.
    temp2-dimunit = `M`.
    temp2-createdat = `/Date(1414583899000)/`.
    temp2-changedat = `/Date(1414583899000)/`.
    INSERT temp2 INTO TABLE temp1.
    temp2-productid = `HT-1061`.
    temp2-typecode = `PR`.
    temp2-category = `Mice`.
    temp2-name = `Speed Mouse`.
    temp2-namelanguage = `E`.
    temp2-description = `Optical USB, PS/2 Mouse, Color: Blue, 3-button-functionality (incl. Scroll wheel)`.
    temp2-descriptionlanguage = `E`.
    temp2-supplierid = `0100000026`.
    temp2-suppliername = `Vente Et Réparation de Ordinateur`.
    temp2-taxtarifcode = 1.
    temp2-measureunit = `EA`.
    temp2-weightmeasure = `0.09`.
    temp2-weightunit = `KG`.
    temp2-currencycode = `EUR`.
    temp2-price = `7.0`.
    temp2-width = `0.07`.
    temp2-depth = `0.15`.
    temp2-height = `0.03`.
    temp2-dimunit = `M`.
    temp2-createdat = `/Date(1414583899000)/`.
    temp2-changedat = `/Date(1414583899000)/`.
    INSERT temp2 INTO TABLE temp1.
    temp2-productid = `HT-1062`.
    temp2-typecode = `PR`.
    temp2-category = `Mice`.
    temp2-name = `Track Mouse`.
    temp2-namelanguage = `E`.
    temp2-description = `Optical USB Mouse, Color: Red, 5-button-functionality(incl. Scroll wheel), Plug&Play`.
    temp2-descriptionlanguage = `E`.
    temp2-supplierid = `0100000027`.
    temp2-suppliername = `Developement Para O Governo`.
    temp2-taxtarifcode = 1.
    temp2-measureunit = `EA`.
    temp2-weightmeasure = `0.03`.
    temp2-weightunit = `KG`.
    temp2-currencycode = `ARS`.
    temp2-price = `11.0`.
    temp2-width = `0.0`.
    temp2-depth = `0.01`.
    temp2-height = `0.04`.
    temp2-dimunit = `M`.
    temp2-createdat = `/Date(1414583899000)/`.
    temp2-changedat = `/Date(1414583899000)/`.
    INSERT temp2 INTO TABLE temp1.
    temp2-productid = `HT-1063`.
    temp2-typecode = `PR`.
    temp2-category = `Keyboards`.
    temp2-name = `Ergonomic Keyboard`.
    temp2-namelanguage = `E`.
    temp2-description = `Ergonomic USB Keyboard for Desktop, Plug&Play`.
    temp2-descriptionlanguage = `E`.
    temp2-supplierid = `0100000028`.
    temp2-suppliername = `Brazil Technologies`.
    temp2-taxtarifcode = 1.
    temp2-measureunit = `EA`.
    temp2-weightmeasure = `2.1`.
    temp2-weightunit = `KG`.
    temp2-currencycode = `BRL`.
    temp2-price = `14.0`.
    temp2-width = `0.5`.
    temp2-depth = `0.21`.
    temp2-height = `0.04`.
    temp2-dimunit = `M`.
    temp2-createdat = `/Date(1414583899000)/`.
    temp2-changedat = `/Date(1414583899000)/`.
    INSERT temp2 INTO TABLE temp1.
    temp2-productid = `HT-1064`.
    temp2-typecode = `PR`.
    temp2-category = `Keyboards`.
    temp2-name = `Internet Keyboard`.
    temp2-namelanguage = `E`.
    temp2-description = `Corded Keyboard with special keys for Internet Usability, USB`.
    temp2-descriptionlanguage = `E`.
    temp2-supplierid = `0100000029`.
    temp2-suppliername = `C.R.T.U.`.
    temp2-taxtarifcode = 1.
    temp2-measureunit = `EA`.
    temp2-weightmeasure = `1.8`.
    temp2-weightunit = `KG`.
    temp2-currencycode = `CAD`.
    temp2-price = `16.0`.
    temp2-width = `0.52`.
    temp2-depth = `0.25`.
    temp2-height = `0.03`.
    temp2-dimunit = `M`.
    temp2-createdat = `/Date(1414583899000)/`.
    temp2-changedat = `/Date(1414583899000)/`.
    INSERT temp2 INTO TABLE temp1.
    temp2-productid = `HT-1065`.
    temp2-typecode = `PR`.
    temp2-category = `Keyboards`.
    temp2-name = `Media Keyboard`.
    temp2-namelanguage = `E`.
    temp2-description = `Corded Ergonomic Keyboard with special keys for Media Usability, USB`.
    temp2-descriptionlanguage = `E`.
    temp2-supplierid = `0100000030`.
    temp2-suppliername = `Jologa`.
    temp2-taxtarifcode = 1.
    temp2-measureunit = `EA`.
    temp2-weightmeasure = `2.3`.
    temp2-weightunit = `KG`.
    temp2-currencycode = `CHF`.
    temp2-price = `26.0`.
    temp2-width = `0.51`.
    temp2-depth = `0.23`.
    temp2-height = `0.04`.
    temp2-dimunit = `M`.
    temp2-createdat = `/Date(1414583899000)/`.
    temp2-changedat = `/Date(1414583899000)/`.
    INSERT temp2 INTO TABLE temp1.
    temp2-productid = `HT-1066`.
    temp2-typecode = `PR`.
    temp2-category = `Mousepads`.
    temp2-name = `Mousepad`.
    temp2-namelanguage = `E`.
    temp2-description = `Nice mouse pad with ITelO Logo`.
    temp2-descriptionlanguage = `E`.
    temp2-supplierid = `0100000031`.
    temp2-suppliername = `Baleda`.
    temp2-taxtarifcode = 1.
    temp2-measureunit = `EA`.
    temp2-weightmeasure = `80.0`.
    temp2-weightunit = `G`.
    temp2-currencycode = `USD`.
    temp2-price = `6.99`.
    temp2-width = `0.15`.
    temp2-depth = `0.06`.
    temp2-height = `0.0`.
    temp2-dimunit = `M`.
    temp2-createdat = `/Date(1414583899000)/`.
    temp2-changedat = `/Date(1414583899000)/`.
    INSERT temp2 INTO TABLE temp1.
    temp2-productid = `HT-1067`.
    temp2-typecode = `PR`.
    temp2-category = `Mousepads`.
    temp2-name = `Ergo Mousepad`.
    temp2-namelanguage = `E`.
    temp2-description = `Ergonomic mouse pad with ITelO Logo`.
    temp2-descriptionlanguage = `E`.
    temp2-supplierid = `0100000032`.
    temp2-suppliername = `Angeré`.
    temp2-taxtarifcode = 1.
    temp2-measureunit = `EA`.
    temp2-weightmeasure = `80.0`.
    temp2-weightunit = `G`.
    temp2-currencycode = `EUR`.
    temp2-price = `8.99`.
    temp2-width = `0.15`.
    temp2-depth = `0.06`.
    temp2-height = `0.0`.
    temp2-dimunit = `M`.
    temp2-createdat = `/Date(1414583899000)/`.
    temp2-changedat = `/Date(1414583899000)/`.
    INSERT temp2 INTO TABLE temp1.
    temp2-productid = `HT-1068`.
    temp2-typecode = `PR`.
    temp2-category = `Mousepads`.
    temp2-name = `Designer Mousepad`.
    temp2-namelanguage = `E`.
    temp2-description = `ITelO Mousepad Special Edition`.
    temp2-descriptionlanguage = `E`.
    temp2-supplierid = `0100000033`.
    temp2-suppliername = `PC Gym Tec`.
    temp2-taxtarifcode = 1.
    temp2-measureunit = `EA`.
    temp2-weightmeasure = `90.0`.
    temp2-weightunit = `G`.
    temp2-currencycode = `USD`.
    temp2-price = `12.99`.
    temp2-width = `0.24`.
    temp2-depth = `0.24`.
    temp2-height = `0.01`.
    temp2-dimunit = `M`.
    temp2-createdat = `/Date(1414583899000)/`.
    temp2-changedat = `/Date(1414583899000)/`.
    INSERT temp2 INTO TABLE temp1.
    temp2-productid = `HT-1069`.
    temp2-typecode = `PR`.
    temp2-category = `Computer system accessories`.
    temp2-name = `Universal card reader`.
    temp2-namelanguage = `E`.
    temp2-description = `Universal card reader`.
    temp2-descriptionlanguage = `E`.
    temp2-supplierid = `0100000034`.
    temp2-suppliername = `Japan Insurance Partner`.
    temp2-taxtarifcode = 1.
    temp2-measureunit = `EA`.
    temp2-weightmeasure = `45.0`.
    temp2-weightunit = `G`.
    temp2-currencycode = `JPY`.
    temp2-price = `14.0`.
    temp2-width = `0.01`.
    temp2-depth = `0.01`.
    temp2-height = `0.0`.
    temp2-dimunit = `M`.
    temp2-createdat = `/Date(1414583899000)/`.
    temp2-changedat = `/Date(1414583899000)/`.
    INSERT temp2 INTO TABLE temp1.
    t_products = temp1.
    CLEAR temp3.
    temp3 = t_products.
    temp4-productid = `HT-1070`.
    temp4-typecode = `PR`.
    temp4-category = `Graphic cards`.
    temp4-name = `Proctra X`.
    temp4-namelanguage = `E`.
    temp4-description = `Proctra X: PCI-E GDDR5 3072MB`.
    temp4-descriptionlanguage = `E`.
    temp4-supplierid = `0100000035`.
    temp4-suppliername = `Entertainment Argentinia`.
    temp4-taxtarifcode = 1.
    temp4-measureunit = `EA`.
    temp4-weightmeasure = `0.255`.
    temp4-weightunit = `KG`.
    temp4-currencycode = `ARS`.
    temp4-price = `70.9`.
    temp4-width = `0.22`.
    temp4-depth = `0.35`.
    temp4-height = `0.17`.
    temp4-dimunit = `M`.
    temp4-createdat = `/Date(1414583899000)/`.
    temp4-changedat = `/Date(1414583899000)/`.
    INSERT temp4 INTO TABLE temp3.
    temp4-productid = `HT-1071`.
    temp4-typecode = `PR`.
    temp4-category = `Graphic cards`.
    temp4-name = `Gladiator MX`.
    temp4-namelanguage = `E`.
    temp4-description = `Gladiator XLN: PCI-E GDDR5 3072MB DVI Out, TV Out low-noise`.
    temp4-descriptionlanguage = `E`.
    temp4-supplierid = `0100000036`.
    temp4-suppliername = `African Gold And Diamond Corporation`.
    temp4-taxtarifcode = 1.
    temp4-measureunit = `EA`.
    temp4-weightmeasure = `0.3`.
    temp4-weightunit = `KG`.
    temp4-currencycode = `ZAR`.
    temp4-price = `81.7`.
    temp4-width = `0.22`.
    temp4-depth = `0.35`.
    temp4-height = `0.17`.
    temp4-dimunit = `M`.
    temp4-createdat = `/Date(1414583899000)/`.
    temp4-changedat = `/Date(1414583899000)/`.
    INSERT temp4 INTO TABLE temp3.
    temp4-productid = `HT-1072`.
    temp4-typecode = `PR`.
    temp4-category = `Graphic cards`.
    temp4-name = `Hurricane GX`.
    temp4-namelanguage = `E`.
    temp4-description = `Hurricane GX: PCI-E 691 GFLOPS game-optimized`.
    temp4-descriptionlanguage = `E`.
    temp4-supplierid = `0100000037`.
    temp4-suppliername = `PicoBit`.
    temp4-taxtarifcode = 1.
    temp4-measureunit = `EA`.
    temp4-weightmeasure = `0.4`.
    temp4-weightunit = `KG`.
    temp4-currencycode = `USD`.
    temp4-price = `101.2`.
    temp4-width = `0.22`.
    temp4-depth = `0.35`.
    temp4-height = `0.17`.
    temp4-dimunit = `M`.
    temp4-createdat = `/Date(1414583899000)/`.
    temp4-changedat = `/Date(1414583899000)/`.
    INSERT temp4 INTO TABLE temp3.
    temp4-productid = `HT-1073`.
    temp4-typecode = `PR`.
    temp4-category = `Graphic cards`.
    temp4-name = `Hurricane GX/LN`.
    temp4-namelanguage = `E`.
    temp4-description = `Hurricane GX/LN: PCI-E 691 GFLOPS game-optimized, low-noise.`.
    temp4-descriptionlanguage = `E`.
    temp4-supplierid = `0100000038`.
    temp4-suppliername = `Bionic Research Lab`.
    temp4-taxtarifcode = 1.
    temp4-measureunit = `EA`.
    temp4-weightmeasure = `0.4`.
    temp4-weightunit = `KG`.
    temp4-currencycode = `EUR`.
    temp4-price = `139.99`.
    temp4-width = `0.22`.
    temp4-depth = `0.35`.
    temp4-height = `0.17`.
    temp4-dimunit = `M`.
    temp4-createdat = `/Date(1414583899000)/`.
    temp4-changedat = `/Date(1414583899000)/`.
    INSERT temp4 INTO TABLE temp3.
    temp4-productid = `HT-1080`.
    temp4-typecode = `PR`.
    temp4-category = `Scanners`.
    temp4-name = `Photo Scan`.
    temp4-namelanguage = `E`.
    temp4-description = `Flatbed scanner - 9.600 × 9.600 dpi - 216 x 297 mm - Hi-Speed USB - Bluetooth`.
    temp4-descriptionlanguage = `E`.
    temp4-supplierid = `0100000039`.
    temp4-suppliername = `Indian IT Trading Company`.
    temp4-taxtarifcode = 1.
    temp4-measureunit = `EA`.
    temp4-weightmeasure = `2.3`.
    temp4-weightunit = `KG`.
    temp4-currencycode = `INR`.
    temp4-price = `129.0`.
    temp4-width = `0.34`.
    temp4-depth = `0.48`.
    temp4-height = `0.05`.
    temp4-dimunit = `M`.
    temp4-createdat = `/Date(1414583899000)/`.
    temp4-changedat = `/Date(1414583899000)/`.
    INSERT temp4 INTO TABLE temp3.
    temp4-productid = `HT-1081`.
    temp4-typecode = `PR`.
    temp4-category = `Scanners`.
    temp4-name = `Power Scan`.
    temp4-namelanguage = `E`.
    temp4-description = `Flatbed scanner - 9.600 × 9.600 dpi - 216 x 297 mm - SCSI for backward compatibility`.
    temp4-descriptionlanguage = `E`.
    temp4-supplierid = `0100000040`.
    temp4-suppliername = `Chemia A Technicznie Fabryka`.
    temp4-taxtarifcode = 1.
    temp4-measureunit = `EA`.
    temp4-weightmeasure = `2.4`.
    temp4-weightunit = `KG`.
    temp4-currencycode = `PLN`.
    temp4-price = `89.0`.
    temp4-width = `0.31`.
    temp4-depth = `0.43`.
    temp4-height = `0.07`.
    temp4-dimunit = `M`.
    temp4-createdat = `/Date(1414583899000)/`.
    temp4-changedat = `/Date(1414583899000)/`.
    INSERT temp4 INTO TABLE temp3.
    temp4-productid = `HT-1082`.
    temp4-typecode = `PR`.
    temp4-category = `Scanners`.
    temp4-name = `Jet Scan Professional`.
    temp4-namelanguage = `E`.
    temp4-description = `Flatbed scanner - Letter - 2400 dpi x 2400 dpi - 216 x 297 mm - add-on module`.
    temp4-descriptionlanguage = `E`.
    temp4-supplierid = `0100000041`.
    temp4-suppliername = `South American IT Company`.
    temp4-taxtarifcode = 1.
    temp4-measureunit = `EA`.
    temp4-weightmeasure = `3.2`.
    temp4-weightunit = `KG`.
    temp4-currencycode = `ARS`.
    temp4-price = `169.0`.
    temp4-width = `0.33`.
    temp4-depth = `0.41`.
    temp4-height = `0.12`.
    temp4-dimunit = `M`.
    temp4-createdat = `/Date(1414583899000)/`.
    temp4-changedat = `/Date(1414583899000)/`.
    INSERT temp4 INTO TABLE temp3.
    temp4-productid = `HT-1083`.
    temp4-typecode = `PR`.
    temp4-category = `Scanners`.
    temp4-name = `Jet Scan Professional`.
    temp4-namelanguage = `E`.
    temp4-description = `Flatbed scanner - A4 - 2400 dpi x 2400 dpi - 216 x 297 mm - add-on module`.
    temp4-descriptionlanguage = `E`.
    temp4-supplierid = `0100000042`.
    temp4-suppliername = `Siwusha`.
    temp4-taxtarifcode = 1.
    temp4-measureunit = `EA`.
    temp4-weightmeasure = `3.2`.
    temp4-weightunit = `KG`.
    temp4-currencycode = `CNY`.
    temp4-price = `189.0`.
    temp4-width = `0.35`.
    temp4-depth = `0.4`.
    temp4-height = `0.1`.
    temp4-dimunit = `M`.
    temp4-createdat = `/Date(1414583899000)/`.
    temp4-changedat = `/Date(1414583899000)/`.
    INSERT temp4 INTO TABLE temp3.
    temp4-productid = `HT-1085`.
    temp4-typecode = `PR`.
    temp4-category = `Multifunction printers`.
    temp4-name = `Copymaster`.
    temp4-namelanguage = `E`.
    temp4-description = `Copymaster`.
    temp4-descriptionlanguage = `E`.
    temp4-supplierid = `0100000043`.
    temp4-suppliername = `Danish Fish Trading Company`.
    temp4-taxtarifcode = 1.
    temp4-measureunit = `EA`.
    temp4-weightmeasure = `23.2`.
    temp4-weightunit = `KG`.
    temp4-currencycode = `DKK`.
    temp4-price = `1499.0`.
    temp4-width = `0.45`.
    temp4-depth = `0.42`.
    temp4-height = `0.22`.
    temp4-dimunit = `M`.
    temp4-createdat = `/Date(1414583899000)/`.
    temp4-changedat = `/Date(1414583899000)/`.
    INSERT temp4 INTO TABLE temp3.
    temp4-productid = `HT-1090`.
    temp4-typecode = `PR`.
    temp4-category = `Speakers`.
    temp4-name = `Surround Sound`.
    temp4-namelanguage = `E`.
    temp4-description = `PC multimedia speakers - 5 Watt (Total)`.
    temp4-descriptionlanguage = `E`.
    temp4-supplierid = `0100000044`.
    temp4-suppliername = `Sorali`.
    temp4-taxtarifcode = 1.
    temp4-measureunit = `EA`.
    temp4-weightmeasure = `3.0`.
    temp4-weightunit = `KG`.
    temp4-currencycode = `EUR`.
    temp4-price = `39.0`.
    temp4-width = `0.12`.
    temp4-depth = `0.1`.
    temp4-height = `0.16`.
    temp4-dimunit = `M`.
    temp4-createdat = `/Date(1414583899000)/`.
    temp4-changedat = `/Date(1414583899000)/`.
    INSERT temp4 INTO TABLE temp3.
    temp4-productid = `HT-1091`.
    temp4-typecode = `PR`.
    temp4-category = `Speakers`.
    temp4-name = `Blaster Extreme`.
    temp4-namelanguage = `E`.
    temp4-description = `PC multimedia speakers - 10 Watt (Total) - 2-way`.
    temp4-descriptionlanguage = `E`.
    temp4-supplierid = `0100000000`.
    temp4-suppliername = `SAP`.
    temp4-taxtarifcode = 1.
    temp4-measureunit = `EA`.
    temp4-weightmeasure = `1.4`.
    temp4-weightunit = `KG`.
    temp4-currencycode = `EUR`.
    temp4-price = `26.0`.
    temp4-width = `0.13`.
    temp4-depth = `0.11`.
    temp4-height = `0.18`.
    temp4-dimunit = `M`.
    temp4-createdat = `/Date(1414583899000)/`.
    temp4-changedat = `/Date(1414583899000)/`.
    INSERT temp4 INTO TABLE temp3.
    temp4-productid = `HT-1092`.
    temp4-typecode = `PR`.
    temp4-category = `Speakers`.
    temp4-name = `Sound Booster`.
    temp4-namelanguage = `E`.
    temp4-description = `PC multimedia speakers - optimized for Blutooth/A2DP`.
    temp4-descriptionlanguage = `E`.
    temp4-supplierid = `0100000001`.
    temp4-suppliername = `Becker Berlin`.
    temp4-taxtarifcode = 1.
    temp4-measureunit = `EA`.
    temp4-weightmeasure = `2.1`.
    temp4-weightunit = `KG`.
    temp4-currencycode = `EUR`.
    temp4-price = `45.0`.
    temp4-width = `0.12`.
    temp4-depth = `0.1`.
    temp4-height = `0.18`.
    temp4-dimunit = `M`.
    temp4-createdat = `/Date(1414583899000)/`.
    temp4-changedat = `/Date(1414583899000)/`.
    INSERT temp4 INTO TABLE temp3.
    temp4-productid = `HT-1095`.
    temp4-typecode = `PR`.
    temp4-category = `Headsets`.
    temp4-name = `Lovely Sound 5.1 Wireless`.
    temp4-namelanguage = `E`.
    temp4-description = `5.1 Headset, 40 Hz-20 kHz, Wireless`.
    temp4-descriptionlanguage = `E`.
    temp4-supplierid = `0100000033`.
    temp4-suppliername = `PC Gym Tec`.
    temp4-taxtarifcode = 1.
    temp4-measureunit = `EA`.
    temp4-weightmeasure = `80.0`.
    temp4-weightunit = `G`.
    temp4-currencycode = `USD`.
    temp4-price = `49.0`.
    temp4-width = `0.24`.
    temp4-depth = `0.02`.
    temp4-height = `0.23`.
    temp4-dimunit = `M`.
    temp4-createdat = `/Date(1414583899000)/`.
    temp4-changedat = `/Date(1414583899000)/`.
    INSERT temp4 INTO TABLE temp3.
    temp4-productid = `HT-1096`.
    temp4-typecode = `PR`.
    temp4-category = `Headsets`.
    temp4-name = `Lovely Sound 5.1`.
    temp4-namelanguage = `E`.
    temp4-description = `5.1 Headset, 40 Hz-20 kHz, 3m cable`.
    temp4-descriptionlanguage = `E`.
    temp4-supplierid = `0100000034`.
    temp4-suppliername = `Japan Insurance Partner`.
    temp4-taxtarifcode = 1.
    temp4-measureunit = `EA`.
    temp4-weightmeasure = `130.0`.
    temp4-weightunit = `G`.
    temp4-currencycode = `JPY`.
    temp4-price = `39.0`.
    temp4-width = `0.25`.
    temp4-depth = `0.02`.
    temp4-height = `0.19`.
    temp4-dimunit = `M`.
    temp4-createdat = `/Date(1414583899000)/`.
    temp4-changedat = `/Date(1414583899000)/`.
    INSERT temp4 INTO TABLE temp3.
    temp4-productid = `HT-1097`.
    temp4-typecode = `PR`.
    temp4-category = `Headsets`.
    temp4-name = `Lovely Sound Stereo`.
    temp4-namelanguage = `E`.
    temp4-description = `5.1 Headset, 40 Hz-20 kHz, 1m cable`.
    temp4-descriptionlanguage = `E`.
    temp4-supplierid = `0100000035`.
    temp4-suppliername = `Entertainment Argentinia`.
    temp4-taxtarifcode = 1.
    temp4-measureunit = `EA`.
    temp4-weightmeasure = `60.0`.
    temp4-weightunit = `G`.
    temp4-currencycode = `ARS`.
    temp4-price = `29.0`.
    temp4-width = `0.21`.
    temp4-depth = `0.02`.
    temp4-height = `0.2`.
    temp4-dimunit = `M`.
    temp4-createdat = `/Date(1414583899000)/`.
    temp4-changedat = `/Date(1414583899000)/`.
    INSERT temp4 INTO TABLE temp3.
    temp4-productid = `HT-1100`.
    temp4-typecode = `PR`.
    temp4-category = `Software`.
    temp4-name = `Smart Office`.
    temp4-namelanguage = `E`.
    temp4-description = `Complete package, 1 User, Office Applications (word processing, spreadsheet, presentations)`.
    temp4-descriptionlanguage = `E`.
    temp4-supplierid = `0100000002`.
    temp4-suppliername = `DelBont Industries`.
    temp4-taxtarifcode = 1.
    temp4-measureunit = `EA`.
    temp4-weightmeasure = `1.2`.
    temp4-weightunit = `KG`.
    temp4-currencycode = `USD`.
    temp4-price = `89.9`.
    temp4-width = `0.15`.
    temp4-depth = `0.07`.
    temp4-height = `0.21`.
    temp4-dimunit = `M`.
    temp4-createdat = `/Date(1414583899000)/`.
    temp4-changedat = `/Date(1414583899000)/`.
    INSERT temp4 INTO TABLE temp3.
    temp4-productid = `HT-1101`.
    temp4-typecode = `PR`.
    temp4-category = `Software`.
    temp4-name = `Smart Design`.
    temp4-namelanguage = `E`.
    temp4-description = `Complete package, 1 User, Image editing, processing`.
    temp4-descriptionlanguage = `E`.
    temp4-supplierid = `0100000003`.
    temp4-suppliername = `Talpa`.
    temp4-taxtarifcode = 1.
    temp4-measureunit = `EA`.
    temp4-weightmeasure = `0.8`.
    temp4-weightunit = `KG`.
    temp4-currencycode = `EUR`.
    temp4-price = `79.9`.
    temp4-width = `0.14`.
    temp4-depth = `0.07`.
    temp4-height = `0.24`.
    temp4-dimunit = `M`.
    temp4-createdat = `/Date(1414583899000)/`.
    temp4-changedat = `/Date(1414583899000)/`.
    INSERT temp4 INTO TABLE temp3.
    temp4-productid = `HT-1102`.
    temp4-typecode = `PR`.
    temp4-category = `Software`.
    temp4-name = `Smart Network`.
    temp4-namelanguage = `E`.
    temp4-description = `Complete package, 1 User, Network Software Utilities, Useful Applications and Documentation`.
    temp4-descriptionlanguage = `E`.
    temp4-supplierid = `0100000004`.
    temp4-suppliername = `Panorama Studios`.
    temp4-taxtarifcode = 1.
    temp4-measureunit = `EA`.
    temp4-weightmeasure = `0.8`.
    temp4-weightunit = `KG`.
    temp4-currencycode = `USD`.
    temp4-price = `69.0`.
    temp4-width = `0.16`.
    temp4-depth = `0.06`.
    temp4-height = `0.27`.
    temp4-dimunit = `M`.
    temp4-createdat = `/Date(1414583899000)/`.
    temp4-changedat = `/Date(1414583899000)/`.
    INSERT temp4 INTO TABLE temp3.
    temp4-productid = `HT-1103`.
    temp4-typecode = `PR`.
    temp4-category = `Software`.
    temp4-name = `Smart Multimedia`.
    temp4-namelanguage = `E`.
    temp4-description = `Complete package, 1 User, different Multimedia applications, playing music, watching DVDs, only with this Smart package`.
    temp4-descriptionlanguage = `E`.
    temp4-supplierid = `0100000005`.
    temp4-suppliername = `TECUM`.
    temp4-taxtarifcode = 1.
    temp4-measureunit = `EA`.
    temp4-weightmeasure = `0.8`.
    temp4-weightunit = `KG`.
    temp4-currencycode = `EUR`.
    temp4-price = `77.0`.
    temp4-width = `0.11`.
    temp4-depth = `0.03`.
    temp4-height = `0.22`.
    temp4-dimunit = `M`.
    temp4-createdat = `/Date(1414583899000)/`.
    temp4-changedat = `/Date(1414583899000)/`.
    INSERT temp4 INTO TABLE temp3.
    temp4-productid = `HT-1104`.
    temp4-typecode = `PR`.
    temp4-category = `Software`.
    temp4-name = `Smart Games`.
    temp4-namelanguage = `E`.
    temp4-description = `Complete package, 1 User, various games for amusement, logic, action, jump&run`.
    temp4-descriptionlanguage = `E`.
    temp4-supplierid = `0100000006`.
    temp4-suppliername = `Asia High tech`.
    temp4-taxtarifcode = 1.
    temp4-measureunit = `EA`.
    temp4-weightmeasure = `1.1`.
    temp4-weightunit = `KG`.
    temp4-currencycode = `JPY`.
    temp4-price = `55.0`.
    temp4-width = `0.1`.
    temp4-depth = `0.03`.
    temp4-height = `0.3`.
    temp4-dimunit = `M`.
    temp4-createdat = `/Date(1414583899000)/`.
    temp4-changedat = `/Date(1414583899000)/`.
    INSERT temp4 INTO TABLE temp3.
    temp4-productid = `HT-1105`.
    temp4-typecode = `PR`.
    temp4-category = `Software`.
    temp4-name = `Smart Internet Antivirus`.
    temp4-namelanguage = `E`.
    temp4-description = `Complete package, 1 User, highly recommended for internet users as anti-virus protection`.
    temp4-descriptionlanguage = `E`.
    temp4-supplierid = `0100000007`.
    temp4-suppliername = `Laurent`.
    temp4-taxtarifcode = 1.
    temp4-measureunit = `EA`.
    temp4-weightmeasure = `0.7`.
    temp4-weightunit = `KG`.
    temp4-currencycode = `EUR`.
    temp4-price = `29.0`.
    temp4-width = `0.16`.
    temp4-depth = `0.04`.
    temp4-height = `0.21`.
    temp4-dimunit = `M`.
    temp4-createdat = `/Date(1414583899000)/`.
    temp4-changedat = `/Date(1414583899000)/`.
    INSERT temp4 INTO TABLE temp3.
    temp4-productid = `HT-1106`.
    temp4-typecode = `PR`.
    temp4-category = `Software`.
    temp4-name = `Smart Firewall`.
    temp4-namelanguage = `E`.
    temp4-description = `Complete package, 1 User, recommended for internet users, protect your PC against cyber-crime`.
    temp4-descriptionlanguage = `E`.
    temp4-supplierid = `0100000008`.
    temp4-suppliername = `AVANTEL`.
    temp4-taxtarifcode = 1.
    temp4-measureunit = `EA`.
    temp4-weightmeasure = `0.9`.
    temp4-weightunit = `KG`.
    temp4-currencycode = `MXN`.
    temp4-price = `34.0`.
    temp4-width = `0.18`.
    temp4-depth = `0.04`.
    temp4-height = `0.23`.
    temp4-dimunit = `M`.
    temp4-createdat = `/Date(1414583899000)/`.
    temp4-changedat = `/Date(1414583899000)/`.
    INSERT temp4 INTO TABLE temp3.
    temp4-productid = `HT-1107`.
    temp4-typecode = `PR`.
    temp4-category = `Software`.
    temp4-name = `Smart Money`.
    temp4-namelanguage = `E`.
    temp4-description = `Complete package, 1 User, bring your money in your mind, see what you have and what you want`.
    temp4-descriptionlanguage = `E`.
    temp4-supplierid = `0100000009`.
    temp4-suppliername = `Telecomunicaciones Star`.
    temp4-taxtarifcode = 1.
    temp4-measureunit = `EA`.
    temp4-weightmeasure = `0.5`.
    temp4-weightunit = `KG`.
    temp4-currencycode = `ARS`.
    temp4-price = `29.9`.
    temp4-width = `0.12`.
    temp4-depth = `0.02`.
    temp4-height = `0.19`.
    temp4-dimunit = `M`.
    temp4-createdat = `/Date(1414583899000)/`.
    temp4-changedat = `/Date(1414583899000)/`.
    INSERT temp4 INTO TABLE temp3.
    temp4-productid = `HT-1110`.
    temp4-typecode = `PR`.
    temp4-category = `Computer system accessories`.
    temp4-name = `PC Lock`.
    temp4-namelanguage = `E`.
    temp4-description = `Robust 3m anti-burglary protection for your laptop computer`.
    temp4-descriptionlanguage = `E`.
    temp4-supplierid = `0100000010`.
    temp4-suppliername = `Pear Computing Services`.
    temp4-taxtarifcode = 1.
    temp4-measureunit = `EA`.
    temp4-weightmeasure = `0.03`.
    temp4-weightunit = `KG`.
    temp4-currencycode = `USD`.
    temp4-price = `8.9`.
    temp4-width = `0.2`.
    temp4-depth = `0.08`.
    temp4-height = `0.04`.
    temp4-dimunit = `M`.
    temp4-createdat = `/Date(1414583899000)/`.
    temp4-changedat = `/Date(1414583899000)/`.
    INSERT temp4 INTO TABLE temp3.
    temp4-productid = `HT-1111`.
    temp4-typecode = `PR`.
    temp4-category = `Computer system accessories`.
    temp4-name = `Notebook Lock`.
    temp4-namelanguage = `E`.
    temp4-description = `Robust 1m anti-burglary protection for your desktop computer`.
    temp4-descriptionlanguage = `E`.
    temp4-supplierid = `0100000011`.
    temp4-suppliername = `Alpine Systems`.
    temp4-taxtarifcode = 1.
    temp4-measureunit = `EA`.
    temp4-weightmeasure = `0.02`.
    temp4-weightunit = `KG`.
    temp4-currencycode = `EUR`.
    temp4-price = `6.9`.
    temp4-width = `0.31`.
    temp4-depth = `0.09`.
    temp4-height = `0.07`.
    temp4-dimunit = `M`.
    temp4-createdat = `/Date(1414583899000)/`.
    temp4-changedat = `/Date(1414583899000)/`.
    INSERT temp4 INTO TABLE temp3.
    temp4-productid = `HT-1112`.
    temp4-typecode = `PR`.
    temp4-category = `Computer system accessories`.
    temp4-name = `Web cam reality`.
    temp4-namelanguage = `E`.
    temp4-description = `Color webcam, color, High-Speed USB`.
    temp4-descriptionlanguage = `E`.
    temp4-supplierid = `0100000012`.
    temp4-suppliername = `New Line Design`.
    temp4-taxtarifcode = 1.
    temp4-measureunit = `EA`.
    temp4-weightmeasure = `0.075`.
    temp4-weightunit = `KG`.
    temp4-currencycode = `GBP`.
    temp4-price = `39.0`.
    temp4-width = `0.09`.
    temp4-depth = `0.08`.
    temp4-height = `0.01`.
    temp4-dimunit = `M`.
    temp4-createdat = `/Date(1414583899000)/`.
    temp4-changedat = `/Date(1414583899000)/`.
    INSERT temp4 INTO TABLE temp3.
    temp4-productid = `HT-1113`.
    temp4-typecode = `PR`.
    temp4-category = `Computer system accessories`.
    temp4-name = `Screen clean`.
    temp4-namelanguage = `E`.
    temp4-description = `10 separately packed screen wipes`.
    temp4-descriptionlanguage = `E`.
    temp4-supplierid = `0100000013`.
    temp4-suppliername = `HEPA Tec`.
    temp4-taxtarifcode = 1.
    temp4-measureunit = `EA`.
    temp4-weightmeasure = `0.05`.
    temp4-weightunit = `KG`.
    temp4-currencycode = `EUR`.
    temp4-price = `2.3`.
    temp4-width = `0.02`.
    temp4-depth = `0.02`.
    temp4-height = `0.0`.
    temp4-dimunit = `M`.
    temp4-createdat = `/Date(1414583899000)/`.
    temp4-changedat = `/Date(1414583899000)/`.
    INSERT temp4 INTO TABLE temp3.
    temp4-productid = `HT-1114`.
    temp4-typecode = `PR`.
    temp4-category = `Computer system accessories`.
    temp4-name = `Fabric bag professional`.
    temp4-namelanguage = `E`.
    temp4-description = `Notebook bag, plenty of room for stationery and writing materials`.
    temp4-descriptionlanguage = `E`.
    temp4-supplierid = `0100000014`.
    temp4-suppliername = `Anav Ideon`.
    temp4-taxtarifcode = 1.
    temp4-measureunit = `EA`.
    temp4-weightmeasure = `1.8`.
    temp4-weightunit = `KG`.
    temp4-currencycode = `USD`.
    temp4-price = `31.0`.
    temp4-width = `0.42`.
    temp4-depth = `0.32`.
    temp4-height = `0.07`.
    temp4-dimunit = `M`.
    temp4-createdat = `/Date(1414583899000)/`.
    temp4-changedat = `/Date(1414583899000)/`.
    INSERT temp4 INTO TABLE temp3.
    temp4-productid = `HT-1115`.
    temp4-typecode = `PR`.
    temp4-category = `Telecommunication`.
    temp4-name = `Wireless DSL Router`.
    temp4-namelanguage = `E`.
    temp4-description = `Wireless DSL Router (available in blue, black and silver)`.
    temp4-descriptionlanguage = `E`.
    temp4-supplierid = `0100000015`.
    temp4-suppliername = `Robert Brown Entertainment`.
    temp4-taxtarifcode = 1.
    temp4-measureunit = `EA`.
    temp4-weightmeasure = `0.45`.
    temp4-weightunit = `KG`.
    temp4-currencycode = `CAD`.
    temp4-price = `49.0`.
    temp4-width = `0.19`.
    temp4-depth = `0.18`.
    temp4-height = `0.05`.
    temp4-dimunit = `M`.
    temp4-createdat = `/Date(1414583899000)/`.
    temp4-changedat = `/Date(1414583899000)/`.
    INSERT temp4 INTO TABLE temp3.
    temp4-productid = `HT-1116`.
    temp4-typecode = `PR`.
    temp4-category = `Telecommunication`.
    temp4-name = `Wireless DSL Router / Repeater`.
    temp4-namelanguage = `E`.
    temp4-description = `Wireless DSL Router / Repeater (available in blue, black and silver)`.
    temp4-descriptionlanguage = `E`.
    temp4-supplierid = `0100000016`.
    temp4-suppliername = `Mexican Oil Trading Company`.
    temp4-taxtarifcode = 1.
    temp4-measureunit = `EA`.
    temp4-weightmeasure = `0.45`.
    temp4-weightunit = `KG`.
    temp4-currencycode = `MXN`.
    temp4-price = `59.0`.
    temp4-width = `0.19`.
    temp4-depth = `0.18`.
    temp4-height = `0.05`.
    temp4-dimunit = `M`.
    temp4-createdat = `/Date(1414583899000)/`.
    temp4-changedat = `/Date(1414583899000)/`.
    INSERT temp4 INTO TABLE temp3.
    temp4-productid = `HT-1117`.
    temp4-typecode = `PR`.
    temp4-category = `Telecommunication`.
    temp4-name = `Wireless DSL Router / Repeater and Print Server`.
    temp4-namelanguage = `E`.
    temp4-description = `Wireless DSL Router / Repeater and Print Server (available in blue, black and silver)`.
    temp4-descriptionlanguage = `E`.
    temp4-supplierid = `0100000017`.
    temp4-suppliername = `Meliva`.
    temp4-taxtarifcode = 1.
    temp4-measureunit = `EA`.
    temp4-weightmeasure = `0.45`.
    temp4-weightunit = `KG`.
    temp4-currencycode = `EUR`.
    temp4-price = `69.0`.
    temp4-width = `0.19`.
    temp4-depth = `0.18`.
    temp4-height = `0.05`.
    temp4-dimunit = `M`.
    temp4-createdat = `/Date(1414583899000)/`.
    temp4-changedat = `/Date(1414583899000)/`.
    INSERT temp4 INTO TABLE temp3.
    temp4-productid = `HT-1118`.
    temp4-typecode = `PR`.
    temp4-category = `Computer system accessories`.
    temp4-name = `USB Stick`.
    temp4-namelanguage = `E`.
    temp4-description = `USB 2.0 High-Speed 64 GB`.
    temp4-descriptionlanguage = `E`.
    temp4-supplierid = `0100000018`.
    temp4-suppliername = `Compostela`.
    temp4-taxtarifcode = 1.
    temp4-measureunit = `EA`.
    temp4-weightmeasure = `0.015`.
    temp4-weightunit = `KG`.
    temp4-currencycode = `ARS`.
    temp4-price = `35.0`.
    temp4-width = `0.02`.
    temp4-depth = `0.09`.
    temp4-height = `0.01`.
    temp4-dimunit = `M`.
    temp4-createdat = `/Date(1414583899000)/`.
    temp4-changedat = `/Date(1414583899000)/`.
    INSERT temp4 INTO TABLE temp3.
    temp4-productid = `HT-1119`.
    temp4-typecode = `PR`.
    temp4-category = `Computer system accessories`.
    temp4-name = `Travel Adapter`.
    temp4-namelanguage = `E`.
    temp4-description = `Universal Travel Adapter`.
    temp4-descriptionlanguage = `E`.
    temp4-supplierid = `0100000010`.
    temp4-suppliername = `Pear Computing Services`.
    temp4-taxtarifcode = 1.
    temp4-measureunit = `EA`.
    temp4-weightmeasure = `88.0`.
    temp4-weightunit = `G`.
    temp4-currencycode = `USD`.
    temp4-price = `79.0`.
    temp4-width = `0.02`.
    temp4-depth = `0.03`.
    temp4-height = `0.04`.
    temp4-dimunit = `M`.
    temp4-createdat = `/Date(1414583899000)/`.
    temp4-changedat = `/Date(1414583899000)/`.
    INSERT temp4 INTO TABLE temp3.
    temp4-productid = `HT-1120`.
    temp4-typecode = `PR`.
    temp4-category = `Keyboards`.
    temp4-name = `Cordless Bluetooth Keyboard, english international`.
    temp4-namelanguage = `E`.
    temp4-description = `Cordless Bluetooth Keyboard with English keys`.
    temp4-descriptionlanguage = `E`.
    temp4-supplierid = `0100000019`.
    temp4-suppliername = `Pateu`.
    temp4-taxtarifcode = 1.
    temp4-measureunit = `EA`.
    temp4-weightmeasure = `1.0`.
    temp4-weightunit = `KG`.
    temp4-currencycode = `EUR`.
    temp4-price = `29.0`.
    temp4-width = `0.51`.
    temp4-depth = `0.23`.
    temp4-height = `0.04`.
    temp4-dimunit = `M`.
    temp4-createdat = `/Date(1414583899000)/`.
    temp4-changedat = `/Date(1414583899000)/`.
    INSERT temp4 INTO TABLE temp3.
    temp4-productid = `HT-1137`.
    temp4-typecode = `PR`.
    temp4-category = `Flat screens`.
    temp4-name = `Flat XXL`.
    temp4-namelanguage = `E`.
    temp4-description = `Optimum Hi-Resolution max. 2048 × 1536 @ 85Hz, Dot Pitch: 0.24mm`.
    temp4-descriptionlanguage = `E`.
    temp4-supplierid = `0100000020`.
    temp4-suppliername = `Russian Electronic Trading Company`.
    temp4-taxtarifcode = 1.
    temp4-measureunit = `EA`.
    temp4-weightmeasure = `18.0`.
    temp4-weightunit = `KG`.
    temp4-currencycode = `RUB`.
    temp4-price = `1430.0`.
    temp4-width = `0.54`.
    temp4-depth = `0.22`.
    temp4-height = `0.38`.
    temp4-dimunit = `M`.
    temp4-createdat = `/Date(1414583899000)/`.
    temp4-changedat = `/Date(1414583899000)/`.
    INSERT temp4 INTO TABLE temp3.
    temp4-productid = `HT-1138`.
    temp4-typecode = `PR`.
    temp4-category = `Mice`.
    temp4-name = `Pocket Mouse`.
    temp4-namelanguage = `E`.
    temp4-description = `Portable pocket Mouse with retracting cord`.
    temp4-descriptionlanguage = `E`.
    temp4-supplierid = `0100000021`.
    temp4-suppliername = `Florida Holiday Company`.
    temp4-taxtarifcode = 1.
    temp4-measureunit = `EA`.
    temp4-weightmeasure = `0.02`.
    temp4-weightunit = `KG`.
    temp4-currencycode = `USD`.
    temp4-price = `23.0`.
    temp4-width = `0.0`.
    temp4-depth = `0.01`.
    temp4-height = `0.01`.
    temp4-dimunit = `M`.
    temp4-createdat = `/Date(1414583899000)/`.
    temp4-changedat = `/Date(1414583899000)/`.
    INSERT temp4 INTO TABLE temp3.
    temp4-productid = `HT-1210`.
    temp4-typecode = `PR`.
    temp4-category = `PCs`.
    temp4-name = `PC Power Station`.
    temp4-namelanguage = `E`.
    temp4-description = `PC Power Station with 3,4 Ghz quad-core, 32 GB DDR3 SDRAM, feels like a PC, Windows 8 Pro`.
    temp4-descriptionlanguage = `E`.
    temp4-supplierid = `0100000022`.
    temp4-suppliername = `Quimica Madrilenos`.
    temp4-taxtarifcode = 1.
    temp4-measureunit = `EA`.
    temp4-weightmeasure = `2.3`.
    temp4-weightunit = `KG`.
    temp4-currencycode = `EUR`.
    temp4-price = `2399.0`.
    temp4-width = `0.28`.
    temp4-depth = `0.31`.
    temp4-height = `0.43`.
    temp4-dimunit = `M`.
    temp4-createdat = `/Date(1414583899000)/`.
    temp4-changedat = `/Date(1414583899000)/`.
    INSERT temp4 INTO TABLE temp3.
    temp4-productid = `HT-1500`.
    temp4-typecode = `PR`.
    temp4-category = `Servers`.
    temp4-name = `Server Basic`.
    temp4-namelanguage = `E`.
    temp4-description = `Dual socket, quad-core processing server with 1333 MHz Front Side Bus with 10Gb connectivity`.
    temp4-descriptionlanguage = `E`.
    temp4-supplierid = `0100000023`.
    temp4-suppliername = `Getränkegroßhandel Janssen`.
    temp4-taxtarifcode = 1.
    temp4-measureunit = `EA`.
    temp4-weightmeasure = `18.0`.
    temp4-weightunit = `KG`.
    temp4-currencycode = `EUR`.
    temp4-price = `5000.0`.
    temp4-width = `0.34`.
    temp4-depth = `0.35`.
    temp4-height = `0.23`.
    temp4-dimunit = `M`.
    temp4-createdat = `/Date(1414583899000)/`.
    temp4-changedat = `/Date(1414583899000)/`.
    INSERT temp4 INTO TABLE temp3.
    t_products = temp3.
    CLEAR temp5.
    temp5 = t_products.
    temp6-productid = `HT-1501`.
    temp6-typecode = `PR`.
    temp6-category = `Servers`.
    temp6-name = `Server Professional`.
    temp6-namelanguage = `E`.
    temp6-description = `Dual socket, quad-core processing server with 1644 MHz Front Side Bus with 10Gb connectivity`.
    temp6-descriptionlanguage = `E`.
    temp6-supplierid = `0100000024`.
    temp6-suppliername = `JaTeCo`.
    temp6-taxtarifcode = 1.
    temp6-measureunit = `EA`.
    temp6-weightmeasure = `25.0`.
    temp6-weightunit = `KG`.
    temp6-currencycode = `JPY`.
    temp6-price = `15000.0`.
    temp6-width = `0.29`.
    temp6-depth = `0.3`.
    temp6-height = `0.27`.
    temp6-dimunit = `M`.
    temp6-createdat = `/Date(1414583899000)/`.
    temp6-changedat = `/Date(1414583899000)/`.
    INSERT temp6 INTO TABLE temp5.
    temp6-productid = `HT-1502`.
    temp6-typecode = `PR`.
    temp6-category = `Servers`.
    temp6-name = `Server Power Pro`.
    temp6-namelanguage = `E`.
    temp6-description = `Dual socket, quad-core processing server with 1644 MHz Front Side Bus with 100Gb connectivity`.
    temp6-descriptionlanguage = `E`.
    temp6-supplierid = `0100000025`.
    temp6-suppliername = `Tessile Casa Di Roma`.
    temp6-taxtarifcode = 1.
    temp6-measureunit = `EA`.
    temp6-weightmeasure = `35.0`.
    temp6-weightunit = `KG`.
    temp6-currencycode = `EUR`.
    temp6-price = `25000.0`.
    temp6-width = `0.22`.
    temp6-depth = `0.27`.
    temp6-height = `0.37`.
    temp6-dimunit = `M`.
    temp6-createdat = `/Date(1414583899000)/`.
    temp6-changedat = `/Date(1414583899000)/`.
    INSERT temp6 INTO TABLE temp5.
    temp6-productid = `HT-1600`.
    temp6-typecode = `PR`.
    temp6-category = `PCs`.
    temp6-name = `Family PC Basic`.
    temp6-namelanguage = `E`.
    temp6-description = `2,8 Ghz dual core, 4 GB DDR3 SDRAM, 500 GB Hard Disc, Graphic Card: Proctra X, Windows 8`.
    temp6-descriptionlanguage = `E`.
    temp6-supplierid = `0100000009`.
    temp6-suppliername = `Telecomunicaciones Star`.
    temp6-taxtarifcode = 1.
    temp6-measureunit = `EA`.
    temp6-weightmeasure = `4.8`.
    temp6-weightunit = `KG`.
    temp6-currencycode = `ARS`.
    temp6-price = `600.0`.
    temp6-width = `0.21`.
    temp6-depth = `0.29`.
    temp6-height = `0.38`.
    temp6-dimunit = `M`.
    temp6-createdat = `/Date(1414583899000)/`.
    temp6-changedat = `/Date(1414583899000)/`.
    INSERT temp6 INTO TABLE temp5.
    temp6-productid = `HT-1601`.
    temp6-typecode = `PR`.
    temp6-category = `PCs`.
    temp6-name = `Family PC Pro`.
    temp6-namelanguage = `E`.
    temp6-description = `2,8 Ghz dual core, 4 GB DDR3 SDRAM, 1000 GB Hard Disc, Graphic Card: Gladiator MX, Windows 8`.
    temp6-descriptionlanguage = `E`.
    temp6-supplierid = `0100000008`.
    temp6-suppliername = `AVANTEL`.
    temp6-taxtarifcode = 1.
    temp6-measureunit = `EA`.
    temp6-weightmeasure = `5.3`.
    temp6-weightunit = `KG`.
    temp6-currencycode = `MXN`.
    temp6-price = `900.0`.
    temp6-width = `0.25`.
    temp6-depth = `0.32`.
    temp6-height = `0.4`.
    temp6-dimunit = `M`.
    temp6-createdat = `/Date(1414583899000)/`.
    temp6-changedat = `/Date(1414583899000)/`.
    INSERT temp6 INTO TABLE temp5.
    temp6-productid = `HT-1602`.
    temp6-typecode = `PR`.
    temp6-category = `PCs`.
    temp6-name = `Gaming Monster`.
    temp6-namelanguage = `E`.
    temp6-description = `3,4 Ghz quad core, 8 GB DDR3 SDRAM, 2000 GB Hard Disc, Graphic Card: Gladiator MX, Windows 8`.
    temp6-descriptionlanguage = `E`.
    temp6-supplierid = `0100000007`.
    temp6-suppliername = `Laurent`.
    temp6-taxtarifcode = 1.
    temp6-measureunit = `EA`.
    temp6-weightmeasure = `5.9`.
    temp6-weightunit = `KG`.
    temp6-currencycode = `EUR`.
    temp6-price = `1200.0`.
    temp6-width = `0.27`.
    temp6-depth = `0.34`.
    temp6-height = `0.47`.
    temp6-dimunit = `M`.
    temp6-createdat = `/Date(1414583899000)/`.
    temp6-changedat = `/Date(1414583899000)/`.
    INSERT temp6 INTO TABLE temp5.
    temp6-productid = `HT-1603`.
    temp6-typecode = `PR`.
    temp6-category = `PCs`.
    temp6-name = `Gaming Monster Pro`.
    temp6-namelanguage = `E`.
    temp6-description = `3,4 Ghz quad core, 16 GB DDR3 SDRAM, 4000 GB Hard Disc, Graphic Card: Hurricane GX, Windows 8`.
    temp6-descriptionlanguage = `E`.
    temp6-supplierid = `0100000006`.
    temp6-suppliername = `Asia High tech`.
    temp6-taxtarifcode = 1.
    temp6-measureunit = `EA`.
    temp6-weightmeasure = `6.8`.
    temp6-weightunit = `KG`.
    temp6-currencycode = `JPY`.
    temp6-price = `1700.0`.
    temp6-width = `0.27`.
    temp6-depth = `0.28`.
    temp6-height = `0.42`.
    temp6-dimunit = `M`.
    temp6-createdat = `/Date(1414583899000)/`.
    temp6-changedat = `/Date(1414583899000)/`.
    INSERT temp6 INTO TABLE temp5.
    temp6-productid = `HT-2000`.
    temp6-typecode = `PR`.
    temp6-category = `Portable Players`.
    temp6-name = `7" Widescreen Portable DVD Player w MP3`.
    temp6-namelanguage = `E`.
    temp6-description = `7" LCD Screen, storage battery holds up to 6 hours!`.
    temp6-descriptionlanguage = `E`.
    temp6-supplierid = `0100000005`.
    temp6-suppliername = `TECUM`.
    temp6-taxtarifcode = 1.
    temp6-measureunit = `EA`.
    temp6-weightmeasure = `0.79`.
    temp6-weightunit = `KG`.
    temp6-currencycode = `EUR`.
    temp6-price = `249.99`.
    temp6-width = `0.21`.
    temp6-depth = `0.19`.
    temp6-height = `0.28`.
    temp6-dimunit = `M`.
    temp6-createdat = `/Date(1414583899000)/`.
    temp6-changedat = `/Date(1414583899000)/`.
    INSERT temp6 INTO TABLE temp5.
    temp6-productid = `HT-2001`.
    temp6-typecode = `PR`.
    temp6-category = `Portable Players`.
    temp6-name = `10" Portable DVD player`.
    temp6-namelanguage = `E`.
    temp6-description = `10" LCD Screen, storage battery holds up to 8 hours`.
    temp6-descriptionlanguage = `E`.
    temp6-supplierid = `0100000004`.
    temp6-suppliername = `Panorama Studios`.
    temp6-taxtarifcode = 1.
    temp6-measureunit = `EA`.
    temp6-weightmeasure = `0.84`.
    temp6-weightunit = `KG`.
    temp6-currencycode = `USD`.
    temp6-price = `449.99`.
    temp6-width = `0.24`.
    temp6-depth = `0.2`.
    temp6-height = `0.29`.
    temp6-dimunit = `M`.
    temp6-createdat = `/Date(1414583899000)/`.
    temp6-changedat = `/Date(1414583899000)/`.
    INSERT temp6 INTO TABLE temp5.
    temp6-productid = `HT-2002`.
    temp6-typecode = `PR`.
    temp6-category = `Portable Players`.
    temp6-name = `Portable DVD Player with 9" LCD Monitor`.
    temp6-namelanguage = `E`.
    temp6-description = `9" LCD Screen, storage holds up to 8 hours, 2 speakers included`.
    temp6-descriptionlanguage = `E`.
    temp6-supplierid = `0100000044`.
    temp6-suppliername = `Sorali`.
    temp6-taxtarifcode = 1.
    temp6-measureunit = `EA`.
    temp6-weightmeasure = `0.72`.
    temp6-weightunit = `KG`.
    temp6-currencycode = `EUR`.
    temp6-price = `853.99`.
    temp6-width = `0.21`.
    temp6-depth = `0.17`.
    temp6-height = `0.14`.
    temp6-dimunit = `M`.
    temp6-createdat = `/Date(1414583899000)/`.
    temp6-changedat = `/Date(1414583899000)/`.
    INSERT temp6 INTO TABLE temp5.
    temp6-productid = `HT-2025`.
    temp6-typecode = `PR`.
    temp6-category = `Computer system accessories`.
    temp6-name = `CD/DVD case: 264 sleeves`.
    temp6-namelanguage = `E`.
    temp6-description = `Organizer and protective case for 264 CDs and DVDs`.
    temp6-descriptionlanguage = `E`.
    temp6-supplierid = `0100000003`.
    temp6-suppliername = `Talpa`.
    temp6-taxtarifcode = 1.
    temp6-measureunit = `EA`.
    temp6-weightmeasure = `0.65`.
    temp6-weightunit = `KG`.
    temp6-currencycode = `EUR`.
    temp6-price = `44.99`.
    temp6-width = `0.13`.
    temp6-depth = `0.13`.
    temp6-height = `0.2`.
    temp6-dimunit = `M`.
    temp6-createdat = `/Date(1414583899000)/`.
    temp6-changedat = `/Date(1414583899000)/`.
    INSERT temp6 INTO TABLE temp5.
    temp6-productid = `HT-2026`.
    temp6-typecode = `PR`.
    temp6-category = `Computer system accessories`.
    temp6-name = `Audio/Video Cable Kit - 4m`.
    temp6-namelanguage = `E`.
    temp6-description = `Quality cables for notebooks and beamers`.
    temp6-descriptionlanguage = `E`.
    temp6-supplierid = `0100000002`.
    temp6-suppliername = `DelBont Industries`.
    temp6-taxtarifcode = 1.
    temp6-measureunit = `EA`.
    temp6-weightmeasure = `0.2`.
    temp6-weightunit = `KG`.
    temp6-currencycode = `USD`.
    temp6-price = `29.99`.
    temp6-width = `0.21`.
    temp6-depth = `0.1`.
    temp6-height = `0.13`.
    temp6-dimunit = `M`.
    temp6-createdat = `/Date(1414583899000)/`.
    temp6-changedat = `/Date(1414583899000)/`.
    INSERT temp6 INTO TABLE temp5.
    temp6-productid = `HT-2027`.
    temp6-typecode = `PR`.
    temp6-category = `Computer system accessories`.
    temp6-name = `Removable CD/DVD Laser Labels`.
    temp6-namelanguage = `E`.
    temp6-description = `Removable jewel case labels, zero residues (100)`.
    temp6-descriptionlanguage = `E`.
    temp6-supplierid = `0100000001`.
    temp6-suppliername = `Becker Berlin`.
    temp6-taxtarifcode = 1.
    temp6-measureunit = `EA`.
    temp6-weightmeasure = `0.15`.
    temp6-weightunit = `KG`.
    temp6-currencycode = `EUR`.
    temp6-price = `8.99`.
    temp6-width = `0.06`.
    temp6-depth = `0.02`.
    temp6-height = `0.02`.
    temp6-dimunit = `M`.
    temp6-createdat = `/Date(1414583899000)/`.
    temp6-changedat = `/Date(1414583899000)/`.
    INSERT temp6 INTO TABLE temp5.
    temp6-productid = `HT-6100`.
    temp6-typecode = `PR`.
    temp6-category = `Beamers`.
    temp6-name = `Beam Breaker B-1`.
    temp6-namelanguage = `E`.
    temp6-description = `720p, DLP beamer max. 8,45 Meter, 2D`.
    temp6-descriptionlanguage = `E`.
    temp6-supplierid = `0100000000`.
    temp6-suppliername = `SAP`.
    temp6-taxtarifcode = 1.
    temp6-measureunit = `EA`.
    temp6-weightmeasure = `1.7`.
    temp6-weightunit = `KG`.
    temp6-currencycode = `EUR`.
    temp6-price = `469.0`.
    temp6-width = `0.3`.
    temp6-depth = `0.23`.
    temp6-height = `0.23`.
    temp6-dimunit = `M`.
    temp6-createdat = `/Date(1414583899000)/`.
    temp6-changedat = `/Date(1414583899000)/`.
    INSERT temp6 INTO TABLE temp5.
    temp6-productid = `HT-6101`.
    temp6-typecode = `PR`.
    temp6-category = `Beamers`.
    temp6-name = `Beam Breaker B-2`.
    temp6-namelanguage = `E`.
    temp6-description = `1080p, DLP max.9,34 Meter, 2D-ready`.
    temp6-descriptionlanguage = `E`.
    temp6-supplierid = `0100000043`.
    temp6-suppliername = `Danish Fish Trading Company`.
    temp6-taxtarifcode = 1.
    temp6-measureunit = `EA`.
    temp6-weightmeasure = `2.0`.
    temp6-weightunit = `KG`.
    temp6-currencycode = `DKK`.
    temp6-price = `679.0`.
    temp6-width = `0.3`.
    temp6-depth = `0.23`.
    temp6-height = `0.23`.
    temp6-dimunit = `M`.
    temp6-createdat = `/Date(1414583899000)/`.
    temp6-changedat = `/Date(1414583899000)/`.
    INSERT temp6 INTO TABLE temp5.
    temp6-productid = `HT-6102`.
    temp6-typecode = `PR`.
    temp6-category = `Beamers`.
    temp6-name = `Beam Breaker B-3`.
    temp6-namelanguage = `E`.
    temp6-description = `1080p, DLP max. 12,3 Meter, 3D-ready`.
    temp6-descriptionlanguage = `E`.
    temp6-supplierid = `0100000042`.
    temp6-suppliername = `Siwusha`.
    temp6-taxtarifcode = 1.
    temp6-measureunit = `EA`.
    temp6-weightmeasure = `2.5`.
    temp6-weightunit = `KG`.
    temp6-currencycode = `CNY`.
    temp6-price = `889.0`.
    temp6-width = `0.3`.
    temp6-depth = `0.23`.
    temp6-height = `0.23`.
    temp6-dimunit = `M`.
    temp6-createdat = `/Date(1414583899000)/`.
    temp6-changedat = `/Date(1414583899000)/`.
    INSERT temp6 INTO TABLE temp5.
    temp6-productid = `HT-6110`.
    temp6-typecode = `PR`.
    temp6-category = `Portable Players`.
    temp6-name = `Play Movie`.
    temp6-namelanguage = `E`.
    temp6-description = `CD-RW, DVD+R/RW, DVD-R/RW, MPEG 2 (Video-DVD), MPEG 4, VCD, SVCD, DivX, Xvid`.
    temp6-descriptionlanguage = `E`.
    temp6-supplierid = `0100000041`.
    temp6-suppliername = `South American IT Company`.
    temp6-taxtarifcode = 1.
    temp6-measureunit = `EA`.
    temp6-weightmeasure = `2.4`.
    temp6-weightunit = `KG`.
    temp6-currencycode = `ARS`.
    temp6-price = `130.0`.
    temp6-width = `0.37`.
    temp6-depth = `0.24`.
    temp6-height = `0.06`.
    temp6-dimunit = `M`.
    temp6-createdat = `/Date(1414583899000)/`.
    temp6-changedat = `/Date(1414583899000)/`.
    INSERT temp6 INTO TABLE temp5.
    temp6-productid = `HT-6111`.
    temp6-typecode = `PR`.
    temp6-category = `Portable Players`.
    temp6-name = `Record Movie`.
    temp6-namelanguage = `E`.
    temp6-description = `160 GB HDD, CD-RW, DVD+R/RW, DVD-R/RW, MPEG 2 (Video-DVD), MPEG 4, VCD, SVCD, DivX, Xvid`.
    temp6-descriptionlanguage = `E`.
    temp6-supplierid = `0100000040`.
    temp6-suppliername = `Chemia A Technicznie Fabryka`.
    temp6-taxtarifcode = 1.
    temp6-measureunit = `EA`.
    temp6-weightmeasure = `3.1`.
    temp6-weightunit = `KG`.
    temp6-currencycode = `PLN`.
    temp6-price = `288.0`.
    temp6-width = `0.38`.
    temp6-depth = `0.26`.
    temp6-height = `0.06`.
    temp6-dimunit = `M`.
    temp6-createdat = `/Date(1414583899000)/`.
    temp6-changedat = `/Date(1414583899000)/`.
    INSERT temp6 INTO TABLE temp5.
    temp6-productid = `HT-6120`.
    temp6-typecode = `PR`.
    temp6-category = `MP3-Players`.
    temp6-name = `ITelo MusickStick`.
    temp6-namelanguage = `E`.
    temp6-description = `64 GB USB Musick-on-a-Stick`.
    temp6-descriptionlanguage = `E`.
    temp6-supplierid = `0100000039`.
    temp6-suppliername = `Indian IT Trading Company`.
    temp6-taxtarifcode = 1.
    temp6-measureunit = `EA`.
    temp6-weightmeasure = `134.0`.
    temp6-weightunit = `G`.
    temp6-currencycode = `INR`.
    temp6-price = `45.0`.
    temp6-width = `0.02`.
    temp6-depth = `0.06`.
    temp6-height = `0.01`.
    temp6-dimunit = `M`.
    temp6-createdat = `/Date(1414583899000)/`.
    temp6-changedat = `/Date(1414583899000)/`.
    INSERT temp6 INTO TABLE temp5.
    temp6-productid = `HT-6121`.
    temp6-typecode = `PR`.
    temp6-category = `MP3-Players`.
    temp6-name = `ITelo Jog-Mate`.
    temp6-namelanguage = `E`.
    temp6-description = `ITelo Jog-Mate 64 GB HDD and Color Display, can play movies`.
    temp6-descriptionlanguage = `E`.
    temp6-supplierid = `0100000038`.
    temp6-suppliername = `Bionic Research Lab`.
    temp6-taxtarifcode = 1.
    temp6-measureunit = `EA`.
    temp6-weightmeasure = `134.0`.
    temp6-weightunit = `G`.
    temp6-currencycode = `EUR`.
    temp6-price = `63.0`.
    temp6-width = `0.05`.
    temp6-depth = `0.08`.
    temp6-height = `0.09`.
    temp6-dimunit = `M`.
    temp6-createdat = `/Date(1414583899000)/`.
    temp6-changedat = `/Date(1414583899000)/`.
    INSERT temp6 INTO TABLE temp5.
    temp6-productid = `HT-6122`.
    temp6-typecode = `PR`.
    temp6-category = `MP3-Players`.
    temp6-name = `Power Pro Player 40`.
    temp6-namelanguage = `E`.
    temp6-description = `MP3-Player with 40 GB HDD and Color Display, can play movies`.
    temp6-descriptionlanguage = `E`.
    temp6-supplierid = `0100000037`.
    temp6-suppliername = `PicoBit`.
    temp6-taxtarifcode = 1.
    temp6-measureunit = `EA`.
    temp6-weightmeasure = `266.0`.
    temp6-weightunit = `G`.
    temp6-currencycode = `USD`.
    temp6-price = `167.0`.
    temp6-width = `0.05`.
    temp6-depth = `0.08`.
    temp6-height = `0.09`.
    temp6-dimunit = `M`.
    temp6-createdat = `/Date(1414583899000)/`.
    temp6-changedat = `/Date(1414583899000)/`.
    INSERT temp6 INTO TABLE temp5.
    temp6-productid = `HT-6123`.
    temp6-typecode = `PR`.
    temp6-category = `MP3-Players`.
    temp6-name = `Power Pro Player 80`.
    temp6-namelanguage = `E`.
    temp6-description = `MP3-Player with 80 GB SSD and Color Display, can play movies`.
    temp6-descriptionlanguage = `E`.
    temp6-supplierid = `0100000036`.
    temp6-suppliername = `African Gold And Diamond Corporation`.
    temp6-taxtarifcode = 1.
    temp6-measureunit = `EA`.
    temp6-weightmeasure = `267.0`.
    temp6-weightunit = `G`.
    temp6-currencycode = `ZAR`.
    temp6-price = `299.0`.
    temp6-width = `0.04`.
    temp6-depth = `0.06`.
    temp6-height = `0.01`.
    temp6-dimunit = `M`.
    temp6-createdat = `/Date(1414583899000)/`.
    temp6-changedat = `/Date(1414583899000)/`.
    INSERT temp6 INTO TABLE temp5.
    temp6-productid = `HT-6130`.
    temp6-typecode = `PR`.
    temp6-category = `TV flat screens`.
    temp6-name = `Flat Watch HD32`.
    temp6-namelanguage = `E`.
    temp6-description = `32-inch, 1366x768 Pixel, 16:9, HDTV ready`.
    temp6-descriptionlanguage = `E`.
    temp6-supplierid = `0100000026`.
    temp6-suppliername = `Vente Et Réparation de Ordinateur`.
    temp6-taxtarifcode = 1.
    temp6-measureunit = `EA`.
    temp6-weightmeasure = `2.6`.
    temp6-weightunit = `KG`.
    temp6-currencycode = `EUR`.
    temp6-price = `1459.0`.
    temp6-width = `0.78`.
    temp6-depth = `0.22`.
    temp6-height = `0.55`.
    temp6-dimunit = `M`.
    temp6-createdat = `/Date(1414583899000)/`.
    temp6-changedat = `/Date(1414583899000)/`.
    INSERT temp6 INTO TABLE temp5.
    temp6-productid = `HT-6131`.
    temp6-typecode = `PR`.
    temp6-category = `TV flat screens`.
    temp6-name = `Flat Watch HD37`.
    temp6-namelanguage = `E`.
    temp6-description = `37-inch, 1366x768 Pixel, 16:9, HDTV ready`.
    temp6-descriptionlanguage = `E`.
    temp6-supplierid = `0100000027`.
    temp6-suppliername = `Developement Para O Governo`.
    temp6-taxtarifcode = 1.
    temp6-measureunit = `EA`.
    temp6-weightmeasure = `2.2`.
    temp6-weightunit = `KG`.
    temp6-currencycode = `ARS`.
    temp6-price = `1199.0`.
    temp6-width = `0.99`.
    temp6-depth = `0.26`.
    temp6-height = `0.61`.
    temp6-dimunit = `M`.
    temp6-createdat = `/Date(1414583899000)/`.
    temp6-changedat = `/Date(1414583899000)/`.
    INSERT temp6 INTO TABLE temp5.
    temp6-productid = `HT-6132`.
    temp6-typecode = `PR`.
    temp6-category = `TV flat screens`.
    temp6-name = `Flat Watch HD41`.
    temp6-namelanguage = `E`.
    temp6-description = `41-inch, 1366x768 Pixel, 16:9, HDTV ready`.
    temp6-descriptionlanguage = `E`.
    temp6-supplierid = `0100000028`.
    temp6-suppliername = `Brazil Technologies`.
    temp6-taxtarifcode = 1.
    temp6-measureunit = `EA`.
    temp6-weightmeasure = `1.8`.
    temp6-weightunit = `KG`.
    temp6-currencycode = `BRL`.
    temp6-price = `899.0`.
    temp6-width = `1.28`.
    temp6-depth = `0.23`.
    temp6-height = `0.79`.
    temp6-dimunit = `M`.
    temp6-createdat = `/Date(1414583899000)/`.
    temp6-changedat = `/Date(1414583899000)/`.
    INSERT temp6 INTO TABLE temp5.
    temp6-productid = `HT-7000`.
    temp6-typecode = `PR`.
    temp6-category = `PDAs/Organizers`.
    temp6-name = `Copperberry`.
    temp6-namelanguage = `E`.
    temp6-description = `Our new multifunctional Handheld with phone function in copper`.
    temp6-descriptionlanguage = `E`.
    temp6-supplierid = `0100000032`.
    temp6-suppliername = `Angeré`.
    temp6-taxtarifcode = 1.
    temp6-measureunit = `EA`.
    temp6-weightmeasure = `0.5`.
    temp6-weightunit = `KG`.
    temp6-currencycode = `EUR`.
    temp6-price = `549.0`.
    temp6-width = `0.08`.
    temp6-depth = `0.13`.
    temp6-height = `0.12`.
    temp6-dimunit = `M`.
    temp6-createdat = `/Date(1414583899000)/`.
    temp6-changedat = `/Date(1414583899000)/`.
    INSERT temp6 INTO TABLE temp5.
    temp6-productid = `HT-7010`.
    temp6-typecode = `PR`.
    temp6-category = `PDAs/Organizers`.
    temp6-name = `Silverberry`.
    temp6-namelanguage = `E`.
    temp6-description = `Our new multifunctional Handheld with phone function in silver`.
    temp6-descriptionlanguage = `E`.
    temp6-supplierid = `0100000031`.
    temp6-suppliername = `Baleda`.
    temp6-taxtarifcode = 1.
    temp6-measureunit = `EA`.
    temp6-weightmeasure = `0.5`.
    temp6-weightunit = `KG`.
    temp6-currencycode = `USD`.
    temp6-price = `549.0`.
    temp6-width = `0.08`.
    temp6-depth = `0.13`.
    temp6-height = `0.12`.
    temp6-dimunit = `M`.
    temp6-createdat = `/Date(1414583899000)/`.
    temp6-changedat = `/Date(1414583899000)/`.
    INSERT temp6 INTO TABLE temp5.
    temp6-productid = `HT-7020`.
    temp6-typecode = `PR`.
    temp6-category = `PDAs/Organizers`.
    temp6-name = `Goldberry`.
    temp6-namelanguage = `E`.
    temp6-description = `Our new multifunctional Handheld with phone function in gold`.
    temp6-descriptionlanguage = `E`.
    temp6-supplierid = `0100000030`.
    temp6-suppliername = `Jologa`.
    temp6-taxtarifcode = 1.
    temp6-measureunit = `EA`.
    temp6-weightmeasure = `0.5`.
    temp6-weightunit = `KG`.
    temp6-currencycode = `CHF`.
    temp6-price = `549.0`.
    temp6-width = `0.08`.
    temp6-depth = `0.13`.
    temp6-height = `0.12`.
    temp6-dimunit = `M`.
    temp6-createdat = `/Date(1414583899000)/`.
    temp6-changedat = `/Date(1414583899000)/`.
    INSERT temp6 INTO TABLE temp5.
    temp6-productid = `HT-7030`.
    temp6-typecode = `PR`.
    temp6-category = `PDAs/Organizers`.
    temp6-name = `Platinberry`.
    temp6-namelanguage = `E`.
    temp6-description = `Our new multifunctional Handheld with phone function in platinum`.
    temp6-descriptionlanguage = `E`.
    temp6-supplierid = `0100000029`.
    temp6-suppliername = `C.R.T.U.`.
    temp6-taxtarifcode = 1.
    temp6-measureunit = `EA`.
    temp6-weightmeasure = `0.5`.
    temp6-weightunit = `KG`.
    temp6-currencycode = `CAD`.
    temp6-price = `549.0`.
    temp6-width = `0.08`.
    temp6-depth = `0.13`.
    temp6-height = `0.12`.
    temp6-dimunit = `M`.
    temp6-createdat = `/Date(1414583899000)/`.
    temp6-changedat = `/Date(1414583899000)/`.
    INSERT temp6 INTO TABLE temp5.
    temp6-productid = `HT-8000`.
    temp6-typecode = `PR`.
    temp6-category = `Notebooks`.
    temp6-name = `ITelO FlexTop I4000`.
    temp6-namelanguage = `E`.
    temp6-description = `Notebook with 2,80 GHz dual core, 4 GB DDR3 SDRAM, 500 GB Hard Disc, Windows 8`.
    temp6-descriptionlanguage = `E`.
    temp6-supplierid = `0100000011`.
    temp6-suppliername = `Alpine Systems`.
    temp6-taxtarifcode = 1.
    temp6-measureunit = `EA`.
    temp6-weightmeasure = `4.0`.
    temp6-weightunit = `KG`.
    temp6-currencycode = `EUR`.
    temp6-price = `799.0`.
    temp6-width = `0.31`.
    temp6-depth = `0.19`.
    temp6-height = `0.03`.
    temp6-dimunit = `M`.
    temp6-createdat = `/Date(1414583899000)/`.
    temp6-changedat = `/Date(1414583899000)/`.
    INSERT temp6 INTO TABLE temp5.
    temp6-productid = `HT-8001`.
    temp6-typecode = `PR`.
    temp6-category = `Notebooks`.
    temp6-name = `ITelO FlexTop I6300c`.
    temp6-namelanguage = `E`.
    temp6-description = `Notebook with 2,80 GHz dual core, 8 GB DDR3 SDRAM, 500 GB Hard Disc, Windows 8`.
    temp6-descriptionlanguage = `E`.
    temp6-supplierid = `0100000012`.
    temp6-suppliername = `New Line Design`.
    temp6-taxtarifcode = 1.
    temp6-measureunit = `EA`.
    temp6-weightmeasure = `4.2`.
    temp6-weightunit = `KG`.
    temp6-currencycode = `GBP`.
    temp6-price = `999.0`.
    temp6-width = `0.32`.
    temp6-depth = `0.2`.
    temp6-height = `0.03`.
    temp6-dimunit = `M`.
    temp6-createdat = `/Date(1414583899000)/`.
    temp6-changedat = `/Date(1414583899000)/`.
    INSERT temp6 INTO TABLE temp5.
    temp6-productid = `HT-8002`.
    temp6-typecode = `PR`.
    temp6-category = `Notebooks`.
    temp6-name = `ITelO FlexTop I9100`.
    temp6-namelanguage = `E`.
    temp6-description = `Notebook with 2,80 GHz quad core, 4 GB DDR3 SDRAM, 1000 GB Hard Disc, Windows 8`.
    temp6-descriptionlanguage = `E`.
    temp6-supplierid = `0100000013`.
    temp6-suppliername = `HEPA Tec`.
    temp6-taxtarifcode = 1.
    temp6-measureunit = `EA`.
    temp6-weightmeasure = `3.5`.
    temp6-weightunit = `KG`.
    temp6-currencycode = `EUR`.
    temp6-price = `1199.0`.
    temp6-width = `0.38`.
    temp6-depth = `0.21`.
    temp6-height = `0.04`.
    temp6-dimunit = `M`.
    temp6-createdat = `/Date(1414583899000)/`.
    temp6-changedat = `/Date(1414583899000)/`.
    INSERT temp6 INTO TABLE temp5.
    temp6-productid = `HT-8003`.
    temp6-typecode = `PR`.
    temp6-category = `Notebooks`.
    temp6-name = `ITelO FlexTop I9800`.
    temp6-namelanguage = `E`.
    temp6-description = `Notebook with 2,80 GHz quad core, 8 GB DDR3 SDRAM, 1000 GB Hard Disc, Windows 8`.
    temp6-descriptionlanguage = `E`.
    temp6-supplierid = `0100000014`.
    temp6-suppliername = `Anav Ideon`.
    temp6-taxtarifcode = 1.
    temp6-measureunit = `EA`.
    temp6-weightmeasure = `3.8`.
    temp6-weightunit = `KG`.
    temp6-currencycode = `USD`.
    temp6-price = `1388.0`.
    temp6-width = `0.48`.
    temp6-depth = `0.31`.
    temp6-height = `0.05`.
    temp6-dimunit = `M`.
    temp6-createdat = `/Date(1414583899000)/`.
    temp6-changedat = `/Date(1414583899000)/`.
    INSERT temp6 INTO TABLE temp5.
    temp6-productid = `HT-9991`.
    temp6-typecode = `PR`.
    temp6-category = `Accessories`.
    temp6-name = `Smartphone Leather Case`.
    temp6-namelanguage = `E`.
    temp6-description = `Button Clasp, Quality Material, 100% Leather, compatible with many smartphone models`.
    temp6-descriptionlanguage = `E`.
    temp6-supplierid = `0100000024`.
    temp6-suppliername = `JaTeCo`.
    temp6-taxtarifcode = 1.
    temp6-measureunit = `EA`.
    temp6-weightmeasure = `0.02`.
    temp6-weightunit = `KG`.
    temp6-currencycode = `JPY`.
    temp6-price = `25.0`.
    temp6-width = `0.48`.
    temp6-depth = `0.31`.
    temp6-height = `0.05`.
    temp6-dimunit = `M`.
    temp6-createdat = `/Date(1414583899000)/`.
    temp6-changedat = `/Date(1414583899000)/`.
    INSERT temp6 INTO TABLE temp5.
    temp6-productid = `HT-9992`.
    temp6-typecode = `PR`.
    temp6-category = `Smartphones`.
    temp6-name = `Smartphone Alpha`.
    temp6-namelanguage = `E`.
    temp6-description = `7 inch 1280x800 HD display (216 ppi), Quad-core processor, 16 GB internal storage (actual formatted capacity will be less), 4325 mAh battery (Up to 8 hours of active use), white or black`.
    temp6-descriptionlanguage = `E`.
    temp6-supplierid = `0100000023`.
    temp6-suppliername = `Getränkegroßhandel Janssen`.
    temp6-taxtarifcode = 1.
    temp6-measureunit = `EA`.
    temp6-weightmeasure = `0.75`.
    temp6-weightunit = `KG`.
    temp6-currencycode = `EUR`.
    temp6-price = `599.0`.
    temp6-width = `0.48`.
    temp6-depth = `0.31`.
    temp6-height = `0.05`.
    temp6-dimunit = `M`.
    temp6-createdat = `/Date(1414583899000)/`.
    temp6-changedat = `/Date(1414583899000)/`.
    INSERT temp6 INTO TABLE temp5.
    temp6-productid = `HT-9993`.
    temp6-typecode = `PR`.
    temp6-category = `Tablets`.
    temp6-name = `Mini Tablet`.
    temp6-namelanguage = `E`.
    temp6-description = `7 inch 1280x800 HD display (216 ppi), Quad-core processor, 16 GB internal storage, 4325 mAh battery (Up to 8 hours of active use)`.
    temp6-descriptionlanguage = `E`.
    temp6-supplierid = `0100000022`.
    temp6-suppliername = `Quimica Madrilenos`.
    temp6-taxtarifcode = 1.
    temp6-measureunit = `EA`.
    temp6-weightmeasure = `3.8`.
    temp6-weightunit = `KG`.
    temp6-currencycode = `EUR`.
    temp6-price = `833.0`.
    temp6-width = `0.48`.
    temp6-depth = `0.31`.
    temp6-height = `0.05`.
    temp6-dimunit = `M`.
    temp6-createdat = `/Date(1414583899000)/`.
    temp6-changedat = `/Date(1414583899000)/`.
    INSERT temp6 INTO TABLE temp5.
    temp6-productid = `HT-9994`.
    temp6-typecode = `PR`.
    temp6-category = `Camcorders`.
    temp6-name = `Camcorder View`.
    temp6-namelanguage = `E`.
    temp6-description = `1920x1080 Full HD, image stabilization reduces blur, 27x Optical / 32x Extended Zoom, wide angle Lens, 2.7" wide LCD display`.
    temp6-descriptionlanguage = `E`.
    temp6-supplierid = `0100000021`.
    temp6-suppliername = `Florida Holiday Company`.
    temp6-taxtarifcode = 1.
    temp6-measureunit = `EA`.
    temp6-weightmeasure = `3.8`.
    temp6-weightunit = `KG`.
    temp6-currencycode = `USD`.
    temp6-price = `1388.0`.
    temp6-width = `0.48`.
    temp6-depth = `0.31`.
    temp6-height = `0.27`.
    temp6-dimunit = `M`.
    temp6-createdat = `/Date(1414583899000)/`.
    temp6-changedat = `/Date(1414583899000)/`.
    INSERT temp6 INTO TABLE temp5.
    temp6-productid = `HT-9995`.
    temp6-typecode = `PR`.
    temp6-category = `Accessories`.
    temp6-name = `Smartphone Cover`.
    temp6-namelanguage = `E`.
    temp6-description = `Durable high quality plastic bump-sleeve, lightweight, protects from scratches, rubber coating, multiple colors available, Accurate design and cut-outs for your device, snap-on design`.
    temp6-descriptionlanguage = `E`.
    temp6-supplierid = `0100000020`.
    temp6-suppliername = `Russian Electronic Trading Company`.
    temp6-taxtarifcode = 1.
    temp6-measureunit = `EA`.
    temp6-weightmeasure = `0.02`.
    temp6-weightunit = `KG`.
    temp6-currencycode = `RUB`.
    temp6-price = `15.0`.
    temp6-width = `0.48`.
    temp6-depth = `0.31`.
    temp6-height = `0.05`.
    temp6-dimunit = `M`.
    temp6-createdat = `/Date(1414583899000)/`.
    temp6-changedat = `/Date(1414583899000)/`.
    INSERT temp6 INTO TABLE temp5.
    t_products = temp5.
    CLEAR temp7.
    temp7 = t_products.
    temp8-productid = `HT-9996`.
    temp8-typecode = `PR`.
    temp8-category = `Accessories`.
    temp8-name = `Tablet Pouch`.
    temp8-namelanguage = `E`.
    temp8-description = `Stylish tablet pouch, protects from scratches, color: black`.
    temp8-descriptionlanguage = `E`.
    temp8-supplierid = `0100000019`.
    temp8-suppliername = `Pateu`.
    temp8-taxtarifcode = 1.
    temp8-measureunit = `EA`.
    temp8-weightmeasure = `0.03`.
    temp8-weightunit = `KG`.
    temp8-currencycode = `EUR`.
    temp8-price = `20.0`.
    temp8-width = `0.25`.
    temp8-depth = `0.4`.
    temp8-height = `0.05`.
    temp8-dimunit = `M`.
    temp8-createdat = `/Date(1414583899000)/`.
    temp8-changedat = `/Date(1414583899000)/`.
    INSERT temp8 INTO TABLE temp7.
    temp8-productid = `HT-9997`.
    temp8-typecode = `PR`.
    temp8-category = `Tablets`.
    temp8-name = `e-Book Reader ReadMe`.
    temp8-namelanguage = `E`.
    temp8-description = `6-Inch E Ink Screen, Access To e-book Store, Adjustable Font Styles and Sizes, Stores Up To 1,000 Books`.
    temp8-descriptionlanguage = `E`.
    temp8-supplierid = `0100000018`.
    temp8-suppliername = `Compostela`.
    temp8-taxtarifcode = 1.
    temp8-measureunit = `EA`.
    temp8-weightmeasure = `3.8`.
    temp8-weightunit = `KG`.
    temp8-currencycode = `ARS`.
    temp8-price = `633.0`.
    temp8-width = `0.48`.
    temp8-depth = `0.31`.
    temp8-height = `0.05`.
    temp8-dimunit = `M`.
    temp8-createdat = `/Date(1414583899000)/`.
    temp8-changedat = `/Date(1414583899000)/`.
    INSERT temp8 INTO TABLE temp7.
    temp8-productid = `HT-9998`.
    temp8-typecode = `PR`.
    temp8-category = `Smartphones`.
    temp8-name = `Smartphone Beta`.
    temp8-namelanguage = `E`.
    temp8-description = `5 Megapixel Camera, Wi-Fi 802.11 b/g/n, Bluetooth, GPS A-GPS support`.
    temp8-descriptionlanguage = `E`.
    temp8-supplierid = `0100000017`.
    temp8-suppliername = `Meliva`.
    temp8-taxtarifcode = 1.
    temp8-measureunit = `EA`.
    temp8-weightmeasure = `0.75`.
    temp8-weightunit = `KG`.
    temp8-currencycode = `EUR`.
    temp8-price = `699.0`.
    temp8-width = `0.48`.
    temp8-depth = `0.31`.
    temp8-height = `0.05`.
    temp8-dimunit = `M`.
    temp8-createdat = `/Date(1414583899000)/`.
    temp8-changedat = `/Date(1414583899000)/`.
    INSERT temp8 INTO TABLE temp7.
    temp8-productid = `HT-9999`.
    temp8-typecode = `PR`.
    temp8-category = `Tablets`.
    temp8-name = `Maxi Tablet`.
    temp8-namelanguage = `E`.
    temp8-description = `10.1-inch Multitouch HD Screen (1280 x 800), 16GB Internal Memory, Wireless N Wi-Fi; Bluetooth, GPS Enabled, 1GHz Dual-Core Processor`.
    temp8-descriptionlanguage = `E`.
    temp8-supplierid = `0100000016`.
    temp8-suppliername = `Mexican Oil Trading Company`.
    temp8-taxtarifcode = 1.
    temp8-measureunit = `EA`.
    temp8-weightmeasure = `3.8`.
    temp8-weightunit = `KG`.
    temp8-currencycode = `MXN`.
    temp8-price = `749.0`.
    temp8-width = `0.48`.
    temp8-depth = `0.31`.
    temp8-height = `0.05`.
    temp8-dimunit = `M`.
    temp8-createdat = `/Date(1414583899000)/`.
    temp8-changedat = `/Date(1414583899000)/`.
    INSERT temp8 INTO TABLE temp7.
    t_products = temp7.

  ENDMETHOD.

ENDCLASS.
