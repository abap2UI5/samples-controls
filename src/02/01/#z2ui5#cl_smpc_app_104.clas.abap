" @keywords tableselectdialog table select dialog sap.m product row columnlistitem objectidentifier text objectnumber column
" @summary Similar to the Select Dialog, the Table Select Dialog presents selectable items in a table-based dialog, with filter functions. You can have single select or multi select mode.
" @origin sap.m.sample.TableSelectDialog - https://sdk.openui5.org/entity/sap.m.TableSelectDialog/sample/sap.m.sample.TableSelectDialog (evidence: live 2026-11-15 - part of a collective run; code changed since)
CLASS /z2ui5/cl_smpc_app_104 DEFINITION PUBLIC.

  PUBLIC SECTION.
    INTERFACES /z2ui5/if_app.

    " the productInput's value, bound two-way: the value help preselects the
    " row matching WHAT IS IN THE FIELD (original _configValueHelpDialog reads
    " byId('productInput').getValue()), and the close handler writes back into it
    DATA product_value TYPE string.

    TYPES:
      BEGIN OF ty_s_product,
        name          TYPE string,
        productid     TYPE string,
        description   TYPE string,
        category      TYPE string,
        maincategory  TYPE string,
        suppliername  TYPE string,
        width         TYPE string,
        depth         TYPE string,
        height        TYPE string,
        dimunit       TYPE string,
        weightmeasure TYPE string,
        weightunit    TYPE string,
        weight_state  TYPE string,
        quantity      TYPE string,
        price         TYPE p LENGTH 8 DECIMALS 2,
        currencycode  TYPE string,
        selected      TYPE abap_bool,
      END OF ty_s_product.
    TYPES temp1_2011651e41 TYPE STANDARD TABLE OF ty_s_product WITH DEFAULT KEY.
DATA t_products TYPE temp1_2011651e41.
    DATA multi_select TYPE abap_bool.
    DATA draggable TYPE abap_bool.
    DATA resizable TYPE abap_bool.
    DATA remember TYPE abap_bool.
    DATA confirm_text TYPE string.

  PROTECTED SECTION.
    DATA client TYPE REF TO /z2ui5/if_client.

    METHODS view_display.
    METHODS on_event.
    METHODS open_dialog IMPORTING multi       TYPE abap_bool DEFAULT abap_false
                                  drag        TYPE abap_bool DEFAULT abap_false
                                  resize      TYPE abap_bool DEFAULT abap_false
                                  rem         TYPE abap_bool DEFAULT abap_false
                                  confirmtext TYPE string    DEFAULT ``
                                  responsive  TYPE abap_bool DEFAULT abap_false.
    METHODS model_init.

  PRIVATE SECTION.
ENDCLASS.


CLASS /z2ui5/cl_smpc_app_104 IMPLEMENTATION.

  METHOD /z2ui5/if_app~main.

    me->client = client.
    IF client->check_on_init( ) IS NOT INITIAL.
      model_init( ).
      view_display( ).
    ELSEIF client->check_on_navigated( ) IS NOT INITIAL.
      view_display( ).
    ELSEIF client->check_on_event( ) IS NOT INITIAL.
      on_event( ).
    ENDIF.

  ENDMETHOD.


  METHOD view_display.

    DATA view TYPE REF TO /z2ui5/cl_ui5_view_builder.
    DATA temp1 TYPE string_table.
    DATA temp2 TYPE string_table.
    view = /z2ui5/cl_ui5_view_builder=>factory( ).

    CLEAR temp1.
    INSERT `myDialog` INTO TABLE temp1.
    INSERT `items` INTO TABLE temp1.
    INSERT `filter` INTO TABLE temp1.
    INSERT `NAME` INTO TABLE temp1.
    INSERT `Contains` INTO TABLE temp1.
    INSERT `${$parameters>/value}` INTO TABLE temp1.
    CLEAR temp2.
    INSERT `valueHelpDialog` INTO TABLE temp2.
    INSERT `items` INTO TABLE temp2.
    INSERT `filter` INTO TABLE temp2.
    INSERT `NAME` INTO TABLE temp2.
    INSERT `Contains` INTO TABLE temp2.
    INSERT `${$parameters>/value}` INTO TABLE temp2.
    view->ele( n = `View` ns = `mvc`
        )->a( n = `xmlns`      v = `sap.m`
        )->a( n = `xmlns:l`    v = `sap.ui.layout`
        )->a( n = `xmlns:mvc`  v = `sap.ui.core.mvc`
        )->a( n = `xmlns:core` v = `sap.ui.core`

        )->ele( n = `dependents` ns = `mvc`
            )->ele( `TableSelectDialog`
                )->a( n = `id`                 v = `myDialog`
                )->a( n = `noDataText`         v = `No Products Found`
                )->a( n = `title`              v = `Select Product`
                )->a( n = `search`             v = client->follow_up_action( val   = client->cs_event-binding_call
                                                                             t_arg = temp1 )
                )->a( n = `confirm`            v = client->_event( `CONFIRM` )
                )->a( n = `cancel`             v = client->_event( `CONFIRM` )
                )->a( n = `multiSelect`        v = client->_bind( multi_select )
                )->a( n = `draggable`          v = client->_bind( draggable )
                )->a( n = `resizable`          v = client->_bind( resizable )
                )->a( n = `rememberSelections` v = client->_bind( remember )
                )->a( n = `confirmButtonText`  v = client->_bind( confirm_text )
                )->a( n = `items`              v = |\{ path: '{ client->_bind_path( t_products ) }', sorter: \{ path: 'NAME', descending: false \} \}|

                )->ele( `ColumnListItem`
                    )->a( n = `vAlign` v = `Middle`
                    )->ele( `cells`
                        )->tag( `ObjectIdentifier`
                            )->a( n = `title` v = `{NAME}`
                            )->a( n = `text`  v = `{PRODUCTID}`
                        )->tag( `Text`
                            )->a( n = `text` v = `{SUPPLIERNAME}`
                        )->tag( `Text`
                            )->a( n = `text` v = `{WIDTH} x {DEPTH} x {HEIGHT} {DIMUNIT}`
                        )->tag( `ObjectNumber`
                            )->a( n = `number` v = `{WEIGHTMEASURE}`
                            )->a( n = `unit`   v = `{WEIGHTUNIT}`
                            )->a( n = `state`  v = `{WEIGHT_STATE}`
                        )->tag( `ObjectNumber`
                            )->a( n = `number` v = |\{ parts:[\{path:'PRICE'\},\{path:'CURRENCYCODE'\}], type: 'sap.ui.model.type.Currency', formatOptions: \{showMeasure: false\} \}|
                            )->a( n = `unit`   v = `{CURRENCYCODE}`

                    )->end(
                )->end(
                )->ele( `columns`
                    )->ele( `Column`
                        )->a( n = `width` v = `12em`
                        )->ele( `header`
                            )->tag( `Text`
                                )->a( n = `text` v = `Product`

                        )->end(
                    )->end(
                    )->ele( `Column`
                        )->a( n = `minScreenWidth` v = `Tablet`
                        )->a( n = `demandPopin`    v = `true`
                        )->ele( `header`
                            )->tag( `Text`
                                )->a( n = `text` v = `Supplier`

                        )->end(
                    )->end(
                    )->ele( `Column`
                        )->a( n = `minScreenWidth` v = `Desktop`
                        )->a( n = `demandPopin`    v = `true`
                        )->a( n = `hAlign`         v = `End`
                        )->ele( `header`
                            )->tag( `Text`
                                )->a( n = `text` v = `Dimensions`

                        )->end(
                    )->end(
                    )->ele( `Column`
                        )->a( n = `minScreenWidth` v = `Desktop`
                        )->a( n = `demandPopin`    v = `true`
                        )->a( n = `hAlign`         v = `Center`
                        )->ele( `header`
                            )->tag( `Text`
                                )->a( n = `text` v = `Weight`

                        )->end(
                    )->end(
                    )->ele( `Column`
                        )->a( n = `hAlign` v = `End`
                        )->ele( `header`
                            )->tag( `Text`
                                )->a( n = `text` v = `Product`

                        )->end(
                    )->end(
                )->end(
            )->end(

            )->ele( `TableSelectDialog`
                )->a( n = `noDataText`        v = `No Products Found`
                )->a( n = `title`             v = `Select Product`
                )->a( n = `search`            v = client->follow_up_action( val   = client->cs_event-binding_call
                                                                            t_arg = temp2 )
                )->a( n = `searchPlaceholder` v = `Search Products`
                )->a( n = `confirm`           v = client->_event( val = `VH_CLOSE` arg = `${$parameters>/selectedItem} ? ${$parameters>/selectedItem}.getCells()[0].getTitle() : ''` )
                )->a( n = `cancel`            v = client->_event( `VH_CLOSE` )
                )->a( n = `showClearButton`   v = `true`
                )->a( n = `id`                v = `valueHelpDialog`
                )->a( n = `items`             v = |\{ path: '{ client->_bind_path( t_products ) }', sorter: \{ path: 'NAME', descending: false \} \}|

                )->ele( `ColumnListItem`
                    )->a( n = `selected` v = `{SELECTED}`
                    )->ele( `cells`
                        )->tag( `ObjectIdentifier`
                            )->a( n = `title` v = `{NAME}`
                            )->a( n = `text`  v = `{PRODUCTID}`
                        )->tag( `Text`
                            )->a( n = `text` v = `{SUPPLIERNAME}`
                        )->tag( `Text`
                            )->a( n = `text` v = `{WIDTH} x {DEPTH} x {HEIGHT} {DIMUNIT}`
                        )->tag( `ObjectNumber`
                            )->a( n = `number` v = `{WEIGHTMEASURE}`
                            )->a( n = `unit`   v = `{WEIGHTUNIT}`
                            )->a( n = `state`  v = `{WEIGHT_STATE}`
                        )->tag( `ObjectNumber`
                            )->a( n = `number` v = |\{ parts:[\{path:'PRICE'\},\{path:'CURRENCYCODE'\}], type: 'sap.ui.model.type.Currency', formatOptions: \{showMeasure: false\} \}|
                            )->a( n = `unit`   v = `{CURRENCYCODE}`

                    )->end(
                )->end(
                )->ele( `columns`
                    )->ele( `Column`
                        )->a( n = `width` v = `12em`
                        )->ele( `header`
                            )->tag( `Text`
                                )->a( n = `text` v = `Product`

                        )->end(
                    )->end(
                    )->ele( `Column`
                        )->a( n = `minScreenWidth` v = `Tablet`
                        )->a( n = `demandPopin`    v = `true`
                        )->ele( `header`
                            )->tag( `Text`
                                )->a( n = `text` v = `Supplier`

                        )->end(
                    )->end(
                    )->ele( `Column`
                        )->a( n = `minScreenWidth` v = `Desktop`
                        )->a( n = `demandPopin`    v = `true`
                        )->a( n = `hAlign`         v = `End`
                        )->ele( `header`
                            )->tag( `Text`
                                )->a( n = `text` v = `Dimensions`

                        )->end(
                    )->end(
                    )->ele( `Column`
                        )->a( n = `minScreenWidth` v = `Desktop`
                        )->a( n = `demandPopin`    v = `true`
                        )->a( n = `hAlign`         v = `Center`
                        )->ele( `header`
                            )->tag( `Text`
                                )->a( n = `text` v = `Weight`

                        )->end(
                    )->end(
                    )->ele( `Column`
                        )->a( n = `hAlign` v = `End`
                        )->ele( `header`
                            )->tag( `Text`
                                )->a( n = `text` v = `Product`

                        )->end(
                    )->end(
                )->end(
            )->end(
        )->end(

        )->ele( n = `VerticalLayout` ns = `l`
            )->a( n = `class` v = `sapUiContentPadding`
            )->a( n = `width` v = `100%`

            )->tag( `Input`
                )->a( n = `id`               v = `productInput`
                )->a( n = `type`             v = `Text`
                )->a( n = `value`            v = client->_bind( product_value )
                )->a( n = `placeholder`      v = `Enter Product ...`
                )->a( n = `showValueHelp`    v = `true`
                )->a( n = `valueHelpRequest` v = client->_event( `VALUE_HELP` )
                )->a( n = `width`            v = `15rem`
                )->a( n = `class`            v = `sapUiSmallMarginBottom`

            )->ele( `Button`
                )->a( n = `class` v = `sapUiSmallMarginBottom`
                )->a( n = `text`  v = `Show Table Select Dialog`
                )->a( n = `press` v = client->_event( `OPEN_1` )

            )->end(
            )->ele( `Button`
                )->a( n = `class` v = `sapUiSmallMarginBottom`
                )->a( n = `text`  v = `Show Table Select Dialog (Multi)`
                )->a( n = `press` v = client->_event( `OPEN_2` )
                )->ele( `customData`
                    )->tag( n = `CustomData` ns = `core`
                        )->a( n = `key`   v = `multi`
                        )->a( n = `value` v = `true`

                )->end(
            )->end(
            )->ele( `Button`
                )->a( n = `class` v = `sapUiSmallMarginBottom`
                )->a( n = `text`  v = `Show Table Select Dialog (draggable=true)`
                )->a( n = `press` v = client->_event( `OPEN_3` )
                )->ele( `customData`
                    )->tag( n = `CustomData` ns = `core`
                        )->a( n = `key`   v = `multi`
                        )->a( n = `value` v = `true`
                    )->tag( n = `CustomData` ns = `core`
                        )->a( n = `key`   v = `draggable`
                        )->a( n = `value` v = `true`

                )->end(
            )->end(
            )->ele( `Button`
                )->a( n = `text`  v = `Show Table Select Dialog (resizable=true)`
                )->a( n = `class` v = `sapUiSmallMarginBottom`
                )->a( n = `press` v = client->_event( `OPEN_4` )
                )->ele( `customData`
                    )->tag( n = `CustomData` ns = `core`
                        )->a( n = `key`   v = `multi`
                        )->a( n = `value` v = `true`
                    )->tag( n = `CustomData` ns = `core`
                        )->a( n = `key`   v = `resizable`
                        )->a( n = `value` v = `true`

                )->end(
            )->end(
            )->ele( `Button`
                )->a( n = `class` v = `sapUiSmallMarginBottom`
                )->a( n = `text`  v = `Show Table Select Dialog (Remember)`
                )->a( n = `press` v = client->_event( `OPEN_5` )
                )->ele( `customData`
                    )->tag( n = `CustomData` ns = `core`
                        )->a( n = `key`   v = `multi`
                        )->a( n = `value` v = `true`
                    )->tag( n = `CustomData` ns = `core`
                        )->a( n = `key`   v = `remember`
                        )->a( n = `value` v = `true`

                )->end(
            )->end(
            )->ele( `Button`
                )->a( n = `text`  v = `Show Table Select Dialog (Custom confirmation button text)`
                )->a( n = `class` v = `sapUiSmallMarginBottom`
                )->a( n = `press` v = client->_event( `OPEN_6` )
                )->ele( `customData`
                    )->tag( n = `CustomData` ns = `core`
                        )->a( n = `key`   v = `multi`
                        )->a( n = `value` v = `true`
                    )->tag( n = `CustomData` ns = `core`
                        )->a( n = `key`   v = `confirmButtonText`
                        )->a( n = `value` v = `Save`

                )->end(
            )->end(
            )->ele( `Button`
                )->a( n = `text`  v = `Show Table Select Dialog with Responsive Padding`
                )->a( n = `class` v = `sapUiSmallMarginBottom`
                )->a( n = `press` v = client->_event( `OPEN_7` )
                )->ele( `customData`
                    )->tag( n = `CustomData` ns = `core`
                        )->a( n = `key`   v = `resizable`
                        )->a( n = `value` v = `true`
                    )->tag( n = `CustomData` ns = `core`
                        )->a( n = `key`   v = `draggable`
                        )->a( n = `value` v = `true`
                    )->tag( n = `CustomData` ns = `core`
                        )->a( n = `key`   v = `responsivePadding`
                        )->a( n = `value` v = `true`

                )->end(
            )->end(
        )->end( ).

    client->view_display( view->stringify( ) ).

  ENDMETHOD.


  METHOD on_event.
        DATA temp3 LIKE LINE OF t_products.
        DATA lr LIKE REF TO temp3.
          DATA temp1 TYPE xsdboolean.
        DATA temp4 TYPE string_table.
        DATA temp6 TYPE string_table.

    CASE client->get_event( ).

      WHEN `OPEN_1`.
        open_dialog( ).

      WHEN `OPEN_2`.
        open_dialog( multi = abap_true ).

      WHEN `OPEN_3`.
        open_dialog( multi = abap_true drag = abap_true ).

      WHEN `OPEN_4`.
        open_dialog( multi = abap_true resize = abap_true ).

      WHEN `OPEN_5`.
        open_dialog( multi = abap_true rem = abap_true ).

      WHEN `OPEN_6`.
        open_dialog( multi = abap_true confirmtext = `Save` ).

      WHEN `OPEN_7`.
        open_dialog( resize = abap_true drag = abap_true responsive = abap_true ).

      WHEN `VALUE_HELP`.
        " preselect the row matching the current input value (original _configValueHelpDialog)
        LOOP AT t_products REFERENCE INTO lr.
          temp1 = boolc( lr->name = product_value ).
          lr->selected = temp1.
        ENDLOOP.
        CLEAR temp4.
        INSERT `valueHelpDialog` INTO TABLE temp4.
        INSERT `open` INTO TABLE temp4.
        client->follow_up_action( val   = client->cs_event-control_by_id
                                  t_arg = temp4 ).

      WHEN `CONFIRM`.
        " handleClose resets the search filter FIRST, on confirm and on cancel
        " alike, so a reopen starts from the full list instead of the filtered
        " one (open( ) clears the search FIELD but never the binding filter)
        CLEAR temp6.
        INSERT `myDialog` INTO TABLE temp6.
        INSERT `items` INTO TABLE temp6.
        INSERT `filter` INTO TABLE temp6.
        client->follow_up_action( val   = client->cs_event-binding_call
                                  t_arg = temp6 ).
        client->message_toast_display( `Selection confirmed` ).

      WHEN `VH_CLOSE`.
        " handleValueHelpClose: the picked row's first cell title lands in the
        " input, and a close with no selection resets it (resetProperty)
        product_value = client->get_event_arg( ).

    ENDCASE.

  ENDMETHOD.


  METHOD open_dialog.
      DATA temp8 TYPE string_table.
      DATA temp10 TYPE string_table.
    DATA temp12 TYPE string_table.

    multi_select = multi.
    draggable    = drag.
    resizable    = resize.
    remember     = rem.
    confirm_text = confirmtext.

    IF responsive = abap_true.
      CLEAR temp8.
      INSERT `myDialog` INTO TABLE temp8.
      INSERT `addStyleClass` INTO TABLE temp8.
      INSERT `sapUiResponsivePadding--header sapUiResponsivePadding--subHeader sapUiResponsivePadding--content sapUiResponsivePadding--footer` INTO TABLE temp8.
      client->follow_up_action( val   = client->cs_event-control_by_id
                                t_arg = temp8 ).
    ELSE.
      CLEAR temp10.
      INSERT `myDialog` INTO TABLE temp10.
      INSERT `removeStyleClass` INTO TABLE temp10.
      INSERT `sapUiResponsivePadding--header sapUiResponsivePadding--subHeader sapUiResponsivePadding--content sapUiResponsivePadding--footer` INTO TABLE temp10.
      client->follow_up_action( val   = client->cs_event-control_by_id
                                t_arg = temp10 ).
    ENDIF.

    CLEAR temp12.
    INSERT `myDialog` INTO TABLE temp12.
    INSERT `open` INTO TABLE temp12.
    client->follow_up_action( val   = client->cs_event-control_by_id
                              t_arg = temp12 ).

  ENDMETHOD.


  METHOD model_init.
    DATA temp14 LIKE t_products.
    DATA temp15 LIKE LINE OF temp14.
    DATA temp16 LIKE t_products.
    DATA temp17 LIKE LINE OF temp16.
    DATA temp18 LIKE t_products.
    DATA temp19 LIKE LINE OF temp18.
    DATA temp20 LIKE LINE OF t_products.
    DATA product LIKE REF TO temp20.
      DATA temp21 TYPE decfloat34.
      DATA weight_num LIKE temp21.
      DATA temp22 TYPE /z2ui5/cl_smpc_app_104=>ty_s_product-weight_state.

    " the original's view seeds the input with this product
    product_value = `Astro Phone 6`.

    CLEAR temp14.
    temp15-name = `Notebook Basic 15`.
    temp15-productid = `HT-1000`.
    temp15-category = `Laptops`.
    temp15-maincategory = `Computer Systems`.
    temp15-suppliername = `Very Best Screens`.
    temp15-description = `Notebook Basic 15 with 2,80 GHz quad core, 15" LCD, 4 GB DDR3 RAM, 500 GB Hard Disc, Windows 8 Pro`.
    temp15-width = `30`.
    temp15-depth = `18`.
    temp15-height = `3`.
    temp15-dimunit = `cm`.
    temp15-weightmeasure = `4.2`.
    temp15-weightunit = `KG`.
    temp15-quantity = `10`.
    temp15-price = '956.00'.
    temp15-currencycode = `EUR`.
    INSERT temp15 INTO TABLE temp14.
    temp15-name = `Notebook Basic 17`.
    temp15-productid = `HT-1001`.
    temp15-category = `Laptops`.
    temp15-maincategory = `Computer Systems`.
    temp15-suppliername = `Very Best Screens`.
    temp15-description = `Notebook Basic 17 with 2,80 GHz quad core, 17" LCD, 4 GB DDR3 RAM, 500 GB Hard Disc, Windows 8 Pro`.
    temp15-width = `29`.
    temp15-depth = `17`.
    temp15-height = `3.1`.
    temp15-dimunit = `cm`.
    temp15-weightmeasure = `4.5`.
    temp15-weightunit = `KG`.
    temp15-quantity = `20`.
    temp15-price = '1249.00'.
    temp15-currencycode = `EUR`.
    INSERT temp15 INTO TABLE temp14.
    temp15-name = `Notebook Basic 18`.
    temp15-productid = `HT-1002`.
    temp15-category = `Laptops`.
    temp15-maincategory = `Computer Systems`.
    temp15-suppliername = `Very Best Screens`.
    temp15-description = `Notebook Basic 18 with 2,80 GHz quad core, 18" LCD, 8 GB DDR3 RAM, 1000 GB Hard Disc, Windows 8 Pro`.
    temp15-width = `28`.
    temp15-depth = `19`.
    temp15-height = `2.5`.
    temp15-dimunit = `cm`.
    temp15-weightmeasure = `4.2`.
    temp15-weightunit = `KG`.
    temp15-quantity = `10`.
    temp15-price = '1570.00'.
    temp15-currencycode = `EUR`.
    INSERT temp15 INTO TABLE temp14.
    temp15-name = `Notebook Basic 19`.
    temp15-productid = `HT-1003`.
    temp15-category = `Laptops`.
    temp15-maincategory = `Computer Systems`.
    temp15-suppliername = `Smartcards`.
    temp15-description = `Notebook Basic 19 with 2,80 GHz quad core, 19" LCD, 8 GB DDR3 RAM, 1000 GB Hard Disc, Windows 8 Pro`.
    temp15-width = `32`.
    temp15-depth = `21`.
    temp15-height = `4`.
    temp15-dimunit = `cm`.
    temp15-weightmeasure = `4.2`.
    temp15-weightunit = `KG`.
    temp15-quantity = `15`.
    temp15-price = '1650.00'.
    temp15-currencycode = `EUR`.
    INSERT temp15 INTO TABLE temp14.
    temp15-name = `ITelO Vault`.
    temp15-productid = `HT-1007`.
    temp15-category = `Accessories`.
    temp15-maincategory = `Computer Components`.
    temp15-suppliername = `Technocom`.
    temp15-description = `Digital Organizer with State-of-the-Art Storage Encryption`.
    temp15-width = `32`.
    temp15-depth = `22`.
    temp15-height = `3`.
    temp15-dimunit = `cm`.
    temp15-weightmeasure = `0.2`.
    temp15-weightunit = `KG`.
    temp15-quantity = `15`.
    temp15-price = '299.00'.
    temp15-currencycode = `EUR`.
    INSERT temp15 INTO TABLE temp14.
    temp15-name = `Notebook Professional 15`.
    temp15-productid = `HT-1010`.
    temp15-category = `Accessories`.
    temp15-maincategory = `Computer Systems`.
    temp15-suppliername = `Very Best Screens`.
    temp15-description = `Notebook Professional 15 with 2,80 GHz quad core, 15" Multitouch LCD, 8 GB DDR3 RAM, 500 GB SSD - DVD-Writer (DVD-R/+R/-RW/-RAM),Windows 8 Pro`.
    temp15-width = `33`.
    temp15-depth = `20`.
    temp15-height = `3`.
    temp15-dimunit = `cm`.
    temp15-weightmeasure = `4.3`.
    temp15-weightunit = `KG`.
    temp15-quantity = `16`.
    temp15-price = '1999.00'.
    temp15-currencycode = `EUR`.
    INSERT temp15 INTO TABLE temp14.
    temp15-name = `Notebook Professional 17`.
    temp15-productid = `HT-1011`.
    temp15-category = `Laptops`.
    temp15-maincategory = `Computer Systems`.
    temp15-suppliername = `Very Best Screens`.
    temp15-description = `Notebook Professional 17 with 2,80 GHz quad core, 17" Multitouch LCD, 8 GB DDR3 RAM, 500 GB SSD - DVD-Writer (DVD-R/+R/-RW/-RAM),Windows 8 Pro`.
    temp15-width = `33`.
    temp15-depth = `23`.
    temp15-height = `2`.
    temp15-dimunit = `cm`.
    temp15-weightmeasure = `4.1`.
    temp15-weightunit = `KG`.
    temp15-quantity = `17`.
    temp15-price = '2299.00'.
    temp15-currencycode = `EUR`.
    INSERT temp15 INTO TABLE temp14.
    temp15-name = `ITelO Vault Net`.
    temp15-productid = `HT-1020`.
    temp15-category = `Accessories`.
    temp15-maincategory = `Computer Components`.
    temp15-suppliername = `Technocom`.
    temp15-description = `Digital Organizer with State-of-the-Art Encryption for Storage and Network Communications`.
    temp15-width = `10`.
    temp15-depth = `1.8`.
    temp15-height = `17`.
    temp15-dimunit = `cm`.
    temp15-weightmeasure = `0.16`.
    temp15-weightunit = `KG`.
    temp15-quantity = `14`.
    temp15-price = '459.00'.
    temp15-currencycode = `EUR`.
    INSERT temp15 INTO TABLE temp14.
    temp15-name = `ITelO Vault SAT`.
    temp15-productid = `HT-1021`.
    temp15-category = `Accessories`.
    temp15-maincategory = `Computer Components`.
    temp15-suppliername = `Technocom`.
    temp15-description = `Digital Organizer with State-of-the-Art Encryption for Storage and Secure Stellite Link`.
    temp15-width = `11`.
    temp15-depth = `1.7`.
    temp15-height = `18`.
    temp15-dimunit = `cm`.
    temp15-weightmeasure = `0.18`.
    temp15-weightunit = `KG`.
    temp15-quantity = `50`.
    temp15-price = '149.00'.
    temp15-currencycode = `EUR`.
    INSERT temp15 INTO TABLE temp14.
    temp15-name = `Comfort Easy`.
    temp15-productid = `HT-1022`.
    temp15-category = `Accessories`.
    temp15-maincategory = `Computer Components`.
    temp15-suppliername = `Technocom`.
    temp15-description = `32 GB Digital Assistant with high-resolution color screen`.
    temp15-width = `84`.
    temp15-depth = `1.5`.
    temp15-height = `14`.
    temp15-dimunit = `cm`.
    temp15-weightmeasure = `0.2`.
    temp15-weightunit = `KG`.
    temp15-quantity = `30`.
    temp15-price = '1679.00'.
    temp15-currencycode = `EUR`.
    INSERT temp15 INTO TABLE temp14.
    temp15-name = `Comfort Senior`.
    temp15-productid = `HT-1023`.
    temp15-category = `Accessories`.
    temp15-maincategory = `Computer Components`.
    temp15-suppliername = `Technocom`.
    temp15-description = `64 GB Digital Assistant with high-resolution color screen and synthesized voice output`.
    temp15-width = `80`.
    temp15-depth = `1.6`.
    temp15-height = `13`.
    temp15-dimunit = `cm`.
    temp15-weightmeasure = `0.8`.
    temp15-weightunit = `KG`.
    temp15-quantity = `24`.
    temp15-price = '512.00'.
    temp15-currencycode = `EUR`.
    INSERT temp15 INTO TABLE temp14.
    temp15-name = `Ergo Screen E-I`.
    temp15-productid = `HT-1030`.
    temp15-category = `Flat Screen Monitors`.
    temp15-maincategory = `Computer Components`.
    temp15-suppliername = `Very Best Screens`.
    temp15-description = `Optimum Hi-Resolution max. 1920 x 1080 @ 85Hz, Dot Pitch: 0.27mm`.
    temp15-width = `37`.
    temp15-depth = `12`.
    temp15-height = `36`.
    temp15-dimunit = `cm`.
    temp15-weightmeasure = `21`.
    temp15-weightunit = `KG`.
    temp15-quantity = `14`.
    temp15-price = '230.00'.
    temp15-currencycode = `EUR`.
    INSERT temp15 INTO TABLE temp14.
    temp15-name = `Ergo Screen E-II`.
    temp15-productid = `HT-1031`.
    temp15-category = `Flat Screen Monitors`.
    temp15-maincategory = `Computer Components`.
    temp15-suppliername = `Very Best Screens`.
    temp15-description = `Optimum Hi-Resolution max. 1920 x 1200 @ 85Hz, Dot Pitch: 0.26mm`.
    temp15-width = `40.8`.
    temp15-depth = `19`.
    temp15-height = `43`.
    temp15-dimunit = `cm`.
    temp15-weightmeasure = `21`.
    temp15-weightunit = `KG`.
    temp15-quantity = `24`.
    temp15-price = '285.00'.
    temp15-currencycode = `EUR`.
    INSERT temp15 INTO TABLE temp14.
    temp15-name = `Ergo Screen E-III`.
    temp15-productid = `HT-1032`.
    temp15-category = `Flat Screen Monitors`.
    temp15-maincategory = `Computer Components`.
    temp15-suppliername = `Very Best Screens`.
    temp15-description = `Optimum Hi-Resolution max. 2560 x 1440 @ 85Hz, Dot Pitch: 0.25mm`.
    temp15-width = `40.8`.
    temp15-depth = `19`.
    temp15-height = `43`.
    temp15-dimunit = `cm`.
    temp15-weightmeasure = `21`.
    temp15-weightunit = `KG`.
    temp15-quantity = `50`.
    temp15-price = '345.00'.
    temp15-currencycode = `EUR`.
    INSERT temp15 INTO TABLE temp14.
    temp15-name = `Flat Basic`.
    temp15-productid = `HT-1035`.
    temp15-category = `Flat Screen Monitors`.
    temp15-maincategory = `Computer Components`.
    temp15-suppliername = `Very Best Screens`.
    temp15-description = `Optimum Hi-Resolution max. 1600 x 1200 @ 85Hz, Dot Pitch: 0.24mm`.
    temp15-width = `39`.
    temp15-depth = `20`.
    temp15-height = `41`.
    temp15-dimunit = `cm`.
    temp15-weightmeasure = `14`.
    temp15-weightunit = `KG`.
    temp15-quantity = `23`.
    temp15-price = '399.00'.
    temp15-currencycode = `EUR`.
    INSERT temp15 INTO TABLE temp14.
    temp15-name = `Flat Future`.
    temp15-productid = `HT-1036`.
    temp15-category = `Flat Screen Monitors`.
    temp15-maincategory = `Computer Components`.
    temp15-suppliername = `Very Best Screens`.
    temp15-description = `Optimum Hi-Resolution max. 2048 x 1080 @ 85Hz, Dot Pitch: 0.26mm`.
    temp15-width = `45`.
    temp15-depth = `26`.
    temp15-height = `46`.
    temp15-dimunit = `cm`.
    temp15-weightmeasure = `15`.
    temp15-weightunit = `KG`.
    temp15-quantity = `22`.
    temp15-price = '430.00'.
    temp15-currencycode = `EUR`.
    INSERT temp15 INTO TABLE temp14.
    temp15-name = `Flat XL`.
    temp15-productid = `HT-1037`.
    temp15-category = `Flat Screen Monitors`.
    temp15-maincategory = `Computer Components`.
    temp15-suppliername = `Very Best Screens`.
    temp15-description = `Optimum Hi-Resolution max. 2016 x 1512 @ 85Hz, Dot Pitch: 0.24mm`.
    temp15-width = `54.5`.
    temp15-depth = `22.1`.
    temp15-height = `39.1`.
    temp15-dimunit = `cm`.
    temp15-weightmeasure = `17`.
    temp15-weightunit = `KG`.
    temp15-quantity = `23`.
    temp15-price = '1230.00'.
    temp15-currencycode = `EUR`.
    INSERT temp15 INTO TABLE temp14.
    temp15-name = `Laser Professional Eco`.
    temp15-productid = `HT-1040`.
    temp15-category = `Printers`.
    temp15-maincategory = `Printers & Scanners`.
    temp15-suppliername = `Alpha Printers`.
    temp15-description = `Print 2400 dpi image quality color documents at speeds of up to 32 ppm (color) or 36 ppm (monochrome), letter/A4. Powerful 500 MHz processor, 512MB of memory`.
    temp15-width = `51`.
    temp15-depth = `46`.
    temp15-height = `30`.
    temp15-dimunit = `cm`.
    temp15-weightmeasure = `32`.
    temp15-weightunit = `KG`.
    temp15-quantity = `21`.
    temp15-price = '830.00'.
    temp15-currencycode = `EUR`.
    INSERT temp15 INTO TABLE temp14.
    temp15-name = `Laser Basic`.
    temp15-productid = `HT-1041`.
    temp15-category = `Printers`.
    temp15-maincategory = `Printers & Scanners`.
    temp15-suppliername = `Alpha Printers`.
    temp15-description = `Up to 22 ppm color or 24 ppm monochrome A4/letter, powerful 500 MHz processor and 128MB of memory`.
    temp15-width = `48`.
    temp15-depth = `42`.
    temp15-height = `26`.
    temp15-dimunit = `cm`.
    temp15-weightmeasure = `23`.
    temp15-weightunit = `KG`.
    temp15-quantity = `8`.
    temp15-price = '490.00'.
    temp15-currencycode = `EUR`.
    INSERT temp15 INTO TABLE temp14.
    temp15-name = `Laser Allround`.
    temp15-productid = `HT-1042`.
    temp15-category = `Printers`.
    temp15-maincategory = `Printers & Scanners`.
    temp15-suppliername = `Alpha Printers`.
    temp15-description = `Print up to 25 ppm letter and 24 ppm A4 color or monochrome, with Available first-page-out-time of less than 13 seconds for monochrome and less than 15 seconds for color`.
    temp15-width = `53`.
    temp15-depth = `50`.
    temp15-height = `65`.
    temp15-dimunit = `cm`.
    temp15-weightmeasure = `17`.
    temp15-weightunit = `KG`.
    temp15-quantity = `9`.
    temp15-price = '349.00'.
    temp15-currencycode = `EUR`.
    INSERT temp15 INTO TABLE temp14.
    temp15-name = `Ultra Jet Super Color`.
    temp15-productid = `HT-1050`.
    temp15-category = `Printers`.
    temp15-maincategory = `Printers & Scanners`.
    temp15-suppliername = `Alpha Printers`.
    temp15-description = `4800 dpi x 1200 dpi - up to 35 ppm (mono) / up to 34 ppm (color) - capacity: 250 sheets - Hi-Speed USB, Ethernet`.
    temp15-width = `41`.
    temp15-depth = `41`.
    temp15-height = `28`.
    temp15-dimunit = `cm`.
    temp15-weightmeasure = `3`.
    temp15-weightunit = `KG`.
    temp15-quantity = `17`.
    temp15-price = '139.00'.
    temp15-currencycode = `EUR`.
    INSERT temp15 INTO TABLE temp14.
    temp15-name = `Ultra Jet Mobile`.
    temp15-productid = `HT-1051`.
    temp15-category = `Printers`.
    temp15-maincategory = `Printers & Scanners`.
    temp15-suppliername = `Printer for All`.
    temp15-description = `1000 dpi x 1000 dpi - up to 35 ppm (mono) / up to 34 ppm (color) - capacity: 250 sheets - Hi-Speed USB - excellent dimensions for the small office`.
    temp15-width = `46`.
    temp15-depth = `32`.
    temp15-height = `25`.
    temp15-dimunit = `cm`.
    temp15-weightmeasure = `1.9`.
    temp15-weightunit = `KG`.
    temp15-quantity = `18`.
    temp15-price = '99.00'.
    temp15-currencycode = `EUR`.
    INSERT temp15 INTO TABLE temp14.
    temp15-name = `Ultra Jet Super Highspeed`.
    temp15-productid = `HT-1052`.
    temp15-category = `Printers`.
    temp15-maincategory = `Printers & Scanners`.
    temp15-suppliername = `Printer for All`.
    temp15-description = `4800 dpi x 1200 dpi - up to 35 ppm (mono) / up to 34 ppm (color) - capacity: 250 sheets - Hi-Speed USB2.0, Ethernet`.
    temp15-width = `41`.
    temp15-depth = `41`.
    temp15-height = `28`.
    temp15-dimunit = `cm`.
    temp15-weightmeasure = `18`.
    temp15-weightunit = `KG`.
    temp15-quantity = `25`.
    temp15-price = '170.00'.
    temp15-currencycode = `EUR`.
    INSERT temp15 INTO TABLE temp14.
    temp15-name = `Multi Print`.
    temp15-productid = `HT-1055`.
    temp15-category = `Multifunction Printers`.
    temp15-maincategory = `Printers & Scanners`.
    temp15-suppliername = `Printer for All`.
    temp15-description = `1000 dpi x 1000 dpi - up to 16 ppm (mono) / up to 15 ppm (color)- capacity 80 sheets - scanner (216 x 297 mm, 1200dpi x 2400dpi)`.
    temp15-width = `55`.
    temp15-depth = `45`.
    temp15-height = `29`.
    temp15-dimunit = `cm`.
    temp15-weightmeasure = `6.3`.
    temp15-weightunit = `KG`.
    temp15-quantity = `16`.
    temp15-price = '99.00'.
    temp15-currencycode = `EUR`.
    INSERT temp15 INTO TABLE temp14.
    temp15-name = `Multi Color`.
    temp15-productid = `HT-1056`.
    temp15-category = `Multifunction Printers`.
    temp15-maincategory = `Printers & Scanners`.
    temp15-suppliername = `Printer for All`.
    temp15-description = `1200 dpi x 1200 dpi - up to 25 ppm (mono) / up to 24 ppm (color)- capacity 80 sheets - scanner (216 x 297 mm, 2400dpi x 4800dpi, high resolution)`.
    temp15-width = `51`.
    temp15-depth = `41.3`.
    temp15-height = `22`.
    temp15-dimunit = `cm`.
    temp15-weightmeasure = `4.3`.
    temp15-weightunit = `KG`.
    temp15-quantity = `5`.
    temp15-price = '119.00'.
    temp15-currencycode = `EUR`.
    INSERT temp15 INTO TABLE temp14.
    temp15-name = `Cordless Mouse`.
    temp15-productid = `HT-1060`.
    temp15-category = `Mice`.
    temp15-maincategory = `Computer Components`.
    temp15-suppliername = `Oxynum`.
    temp15-description = `Cordless Optical USB Mice, Laptop, Color: Black, Plug&Play`.
    temp15-width = `6`.
    temp15-depth = `14.5`.
    temp15-height = `3.5`.
    temp15-dimunit = `cm`.
    temp15-weightmeasure = `0.09`.
    temp15-weightunit = `KG`.
    temp15-quantity = `25`.
    temp15-price = '9.00'.
    temp15-currencycode = `EUR`.
    INSERT temp15 INTO TABLE temp14.
    temp15-name = `Speed Mouse`.
    temp15-productid = `HT-1061`.
    temp15-category = `Mice`.
    temp15-maincategory = `Computer Components`.
    temp15-suppliername = `Oxynum`.
    temp15-description = `Optical USB, PS/2 Mouse, Color: Blue, 3-button-functionality (incl. Scroll wheel)`.
    temp15-width = `7`.
    temp15-depth = `15`.
    temp15-height = `3.1`.
    temp15-dimunit = `cm`.
    temp15-weightmeasure = `0.09`.
    temp15-weightunit = `KG`.
    temp15-quantity = `12`.
    temp15-price = '7.00'.
    temp15-currencycode = `EUR`.
    INSERT temp15 INTO TABLE temp14.
    temp15-name = `Track Mouse`.
    temp15-productid = `HT-1062`.
    temp15-category = `Mice`.
    temp15-maincategory = `Computer Components`.
    temp15-suppliername = `Oxynum`.
    temp15-description = `Optical USB Mouse, Color: Red, 5-button-functionality(incl. Scroll wheel), Plug&Play`.
    temp15-width = `3`.
    temp15-depth = `7`.
    temp15-height = `4`.
    temp15-dimunit = `cm`.
    temp15-weightmeasure = `0.03`.
    temp15-weightunit = `KG`.
    temp15-quantity = `12`.
    temp15-price = '11.00'.
    temp15-currencycode = `EUR`.
    INSERT temp15 INTO TABLE temp14.
    temp15-name = `Ergonomic Keyboard`.
    temp15-productid = `HT-1063`.
    temp15-category = `Keyboards`.
    temp15-maincategory = `Computer Components`.
    temp15-suppliername = `Oxynum`.
    temp15-description = `Ergonomic USB Keyboard for Desktop, Plug&Play`.
    temp15-width = `50`.
    temp15-depth = `21`.
    temp15-height = `3.5`.
    temp15-dimunit = `cm`.
    temp15-weightmeasure = `2.1`.
    temp15-weightunit = `KG`.
    temp15-quantity = `50`.
    temp15-price = '14.00'.
    temp15-currencycode = `EUR`.
    INSERT temp15 INTO TABLE temp14.
    temp15-name = `Internet Keyboard`.
    temp15-productid = `HT-1064`.
    temp15-category = `Keyboards`.
    temp15-maincategory = `Computer Components`.
    temp15-suppliername = `Oxynum`.
    temp15-description = `Corded Keyboard with special keys for Internet Usability, USB`.
    temp15-width = `52`.
    temp15-depth = `25`.
    temp15-height = `3`.
    temp15-dimunit = `cm`.
    temp15-weightmeasure = `1.8`.
    temp15-weightunit = `KG`.
    temp15-quantity = `35`.
    temp15-price = '16.00'.
    temp15-currencycode = `EUR`.
    INSERT temp15 INTO TABLE temp14.
    temp15-name = `Media Keyboard`.
    temp15-productid = `HT-1065`.
    temp15-category = `Keyboards`.
    temp15-maincategory = `Computer Components`.
    temp15-suppliername = `Oxynum`.
    temp15-description = `Corded Ergonomic Keyboard with special keys for Media Usability, USB`.
    temp15-width = `51.4`.
    temp15-depth = `23`.
    temp15-height = `4`.
    temp15-dimunit = `cm`.
    temp15-weightmeasure = `2.3`.
    temp15-weightunit = `KG`.
    temp15-quantity = `26`.
    temp15-price = '26.00'.
    temp15-currencycode = `EUR`.
    INSERT temp15 INTO TABLE temp14.
    temp15-name = `Mousepad`.
    temp15-productid = `HT-1066`.
    temp15-category = `Mousepads`.
    temp15-maincategory = `Computer Components`.
    temp15-suppliername = `Oxynum`.
    temp15-description = `Nice mouse pad with ITelO Logo`.
    temp15-width = `15`.
    temp15-depth = `6`.
    temp15-height = `0.2`.
    temp15-dimunit = `cm`.
    temp15-weightmeasure = `80`.
    temp15-weightunit = `G`.
    temp15-quantity = `12`.
    temp15-price = '6.99'.
    temp15-currencycode = `EUR`.
    INSERT temp15 INTO TABLE temp14.
    temp15-name = `Ergo Mousepad`.
    temp15-productid = `HT-1067`.
    temp15-category = `Mousepads`.
    temp15-maincategory = `Computer Components`.
    temp15-suppliername = `Oxynum`.
    temp15-description = `Ergonomic mouse pad with ITelO Logo`.
    temp15-width = `15`.
    temp15-depth = `6`.
    temp15-height = `0.2`.
    temp15-dimunit = `cm`.
    temp15-weightmeasure = `80`.
    temp15-weightunit = `G`.
    temp15-quantity = `16`.
    temp15-price = '8.99'.
    temp15-currencycode = `EUR`.
    INSERT temp15 INTO TABLE temp14.
    temp15-name = `Designer Mousepad`.
    temp15-productid = `HT-1068`.
    temp15-category = `Mousepads`.
    temp15-maincategory = `Computer Components`.
    temp15-suppliername = `Fasttech`.
    temp15-description = `ITelO Mousepad Special Edition`.
    temp15-width = `24`.
    temp15-depth = `24`.
    temp15-height = `0.6`.
    temp15-dimunit = `cm`.
    temp15-weightmeasure = `90`.
    temp15-weightunit = `G`.
    temp15-quantity = `26`.
    temp15-price = '12.99'.
    temp15-currencycode = `EUR`.
    INSERT temp15 INTO TABLE temp14.
    temp15-name = `Universal card reader`.
    temp15-productid = `HT-1069`.
    temp15-category = `Computer System Accessories`.
    temp15-maincategory = `Computer Systems`.
    temp15-suppliername = `Fasttech`.
    temp15-description = `Universal card reader`.
    temp15-width = `6`.
    temp15-depth = `6`.
    temp15-height = `3`.
    temp15-dimunit = `cm`.
    temp15-weightmeasure = `45`.
    temp15-weightunit = `G`.
    temp15-quantity = `22`.
    temp15-price = '14.00'.
    temp15-currencycode = `EUR`.
    INSERT temp15 INTO TABLE temp14.
    temp15-name = `Proctra X`.
    temp15-productid = `HT-1070`.
    temp15-category = `Graphic Cards`.
    temp15-maincategory = `Computer Components`.
    temp15-suppliername = `Ultrasonic United`.
    temp15-description = `Proctra X: PCI-E GDDR5 3072MB`.
    temp15-width = `22`.
    temp15-depth = `35`.
    temp15-height = `17`.
    temp15-dimunit = `cm`.
    temp15-weightmeasure = `0.255`.
    temp15-weightunit = `KG`.
    temp15-quantity = `15`.
    temp15-price = '70.90'.
    temp15-currencycode = `EUR`.
    INSERT temp15 INTO TABLE temp14.
    temp15-name = `Gladiator MX`.
    temp15-productid = `HT-1071`.
    temp15-category = `Graphic Cards`.
    temp15-maincategory = `Computer Components`.
    temp15-suppliername = `Ultrasonic United`.
    temp15-description = `Gladiator XLN: PCI-E GDDR5 3072MB DVI Out, TV Out low-noise`.
    temp15-width = `22`.
    temp15-depth = `35`.
    temp15-height = `17`.
    temp15-dimunit = `cm`.
    temp15-weightmeasure = `0.3`.
    temp15-weightunit = `KG`.
    temp15-quantity = `16`.
    temp15-price = '81.70'.
    temp15-currencycode = `EUR`.
    INSERT temp15 INTO TABLE temp14.
    temp15-name = `Hurricane GX`.
    temp15-productid = `HT-1072`.
    temp15-category = `Graphic Cards`.
    temp15-maincategory = `Computer Components`.
    temp15-suppliername = `Ultrasonic United`.
    temp15-description = `Hurricane GX: PCI-E 691 GFLOPS game-optimized`.
    temp15-width = `22`.
    temp15-depth = `35`.
    temp15-height = `17`.
    temp15-dimunit = `cm`.
    temp15-weightmeasure = `0.4`.
    temp15-weightunit = `KG`.
    temp15-quantity = `13`.
    temp15-price = '101.20'.
    temp15-currencycode = `EUR`.
    INSERT temp15 INTO TABLE temp14.
    temp15-name = `Hurricane GX/LN`.
    temp15-productid = `HT-1073`.
    temp15-category = `Graphic Cards`.
    temp15-maincategory = `Computer Components`.
    temp15-suppliername = `Smartcards`.
    temp15-description = `Hurricane GX/LN: PCI-E 691 GFLOPS game-optimized, low-noise.`.
    temp15-width = `22`.
    temp15-depth = `35`.
    temp15-height = `17`.
    temp15-dimunit = `cm`.
    temp15-weightmeasure = `0.4`.
    temp15-weightunit = `KG`.
    temp15-quantity = `5`.
    temp15-price = '139.99'.
    temp15-currencycode = `EUR`.
    INSERT temp15 INTO TABLE temp14.
    temp15-name = `Photo Scan`.
    temp15-productid = `HT-1080`.
    temp15-category = `Scanners`.
    temp15-maincategory = `Printers & Scanners`.
    temp15-suppliername = `Printer for All`.
    temp15-description = `Flatbed scanner - 9.600 × 9.600 dpi - 216 x 297 mm - Hi-Speed USB - Bluetooth`.
    temp15-width = `34`.
    temp15-depth = `48`.
    temp15-height = `5`.
    temp15-dimunit = `cm`.
    temp15-weightmeasure = `2.3`.
    temp15-weightunit = `KG`.
    temp15-quantity = `8`.
    temp15-price = '129.00'.
    temp15-currencycode = `EUR`.
    INSERT temp15 INTO TABLE temp14.
    temp15-name = `Power Scan`.
    temp15-productid = `HT-1081`.
    temp15-category = `Scanners`.
    temp15-maincategory = `Printers & Scanners`.
    temp15-suppliername = `Printer for All`.
    temp15-description = `Flatbed scanner - 9.600 × 9.600 dpi - 216 x 297 mm - SCSI for backward compatibility`.
    temp15-width = `31`.
    temp15-depth = `43`.
    temp15-height = `7`.
    temp15-dimunit = `cm`.
    temp15-weightmeasure = `2.4`.
    temp15-weightunit = `KG`.
    temp15-quantity = `11`.
    temp15-price = '89.00'.
    temp15-currencycode = `EUR`.
    INSERT temp15 INTO TABLE temp14.
    temp15-name = `Jet Scan Professional`.
    temp15-productid = `HT-1082`.
    temp15-category = `Scanners`.
    temp15-maincategory = `Printers & Scanners`.
    temp15-suppliername = `Printer for All`.
    temp15-description = `Flatbed scanner - Letter - 2400 dpi x 2400 dpi - 216 x 297 mm - add-on module`.
    temp15-width = `33`.
    temp15-depth = `41`.
    temp15-height = `12`.
    temp15-dimunit = `cm`.
    temp15-weightmeasure = `3.2`.
    temp15-weightunit = `KG`.
    temp15-quantity = `13`.
    temp15-price = '169.00'.
    temp15-currencycode = `EUR`.
    INSERT temp15 INTO TABLE temp14.
    temp15-name = `Jet Scan Professional`.
    temp15-productid = `HT-1083`.
    temp15-category = `Scanners`.
    temp15-maincategory = `Printers & Scanners`.
    temp15-suppliername = `Printer for All`.
    temp15-description = `Flatbed scanner - A4 - 2400 dpi x 2400 dpi - 216 x 297 mm - add-on module`.
    temp15-width = `35`.
    temp15-depth = `40`.
    temp15-height = `10`.
    temp15-dimunit = `cm`.
    temp15-weightmeasure = `3.2`.
    temp15-weightunit = `KG`.
    temp15-quantity = `10`.
    temp15-price = '189.00'.
    temp15-currencycode = `EUR`.
    INSERT temp15 INTO TABLE temp14.
    temp15-name = `Copymaster`.
    temp15-productid = `HT-1085`.
    temp15-category = `Multifunction Printers`.
    temp15-maincategory = `Printers & Scanners`.
    temp15-suppliername = `Alpha Printers`.
    temp15-description = `Copymaster`.
    temp15-width = `45`.
    temp15-depth = `42`.
    temp15-height = `22`.
    temp15-dimunit = `cm`.
    temp15-weightmeasure = `23.2`.
    temp15-weightunit = `KG`.
    temp15-quantity = `10`.
    temp15-price = '1499.00'.
    temp15-currencycode = `EUR`.
    INSERT temp15 INTO TABLE temp14.
    temp15-name = `Surround Sound`.
    temp15-productid = `HT-1090`.
    temp15-category = `Speakers`.
    temp15-maincategory = `Computer Components`.
    temp15-suppliername = `Speaker Experts`.
    temp15-description = `PC multimedia speakers - 5 Watt (Total)`.
    temp15-width = `12`.
    temp15-depth = `10`.
    temp15-height = `16`.
    temp15-dimunit = `cm`.
    temp15-weightmeasure = `3`.
    temp15-weightunit = `KG`.
    temp15-quantity = `20`.
    temp15-price = '39.00'.
    temp15-currencycode = `EUR`.
    INSERT temp15 INTO TABLE temp14.
    temp15-name = `Blaster Extreme`.
    temp15-productid = `HT-1091`.
    temp15-category = `Speakers`.
    temp15-maincategory = `Computer Components`.
    temp15-suppliername = `Speaker Experts`.
    temp15-description = `PC multimedia speakers - 10 Watt (Total) - 2-way`.
    temp15-width = `13`.
    temp15-depth = `11`.
    temp15-height = `17.5`.
    temp15-dimunit = `cm`.
    temp15-weightmeasure = `1.4`.
    temp15-weightunit = `KG`.
    temp15-quantity = `15`.
    temp15-price = '26.00'.
    temp15-currencycode = `EUR`.
    INSERT temp15 INTO TABLE temp14.
    temp15-name = `Sound Booster`.
    temp15-productid = `HT-1092`.
    temp15-category = `Speakers`.
    temp15-maincategory = `Computer Components`.
    temp15-suppliername = `Speaker Experts`.
    temp15-description = `PC multimedia speakers - optimized for Blutooth/A2DP`.
    temp15-width = `12.4`.
    temp15-depth = `10.4`.
    temp15-height = `18.1`.
    temp15-dimunit = `cm`.
    temp15-weightmeasure = `2.1`.
    temp15-weightunit = `KG`.
    temp15-quantity = `50`.
    temp15-price = '45.00'.
    temp15-currencycode = `EUR`.
    INSERT temp15 INTO TABLE temp14.
    temp15-name = `Lovely Sound 5.1 Wireless`.
    temp15-productid = `HT-1095`.
    temp15-category = `Accessories`.
    temp15-maincategory = `Computer Components`.
    temp15-suppliername = `Fasttech`.
    temp15-description = `5.1 Headset, 40 Hz-20 kHz, Wireless`.
    temp15-width = `24`.
    temp15-depth = `19`.
    temp15-height = `23`.
    temp15-dimunit = `cm`.
    temp15-weightmeasure = `80`.
    temp15-weightunit = `G`.
    temp15-quantity = `12`.
    temp15-price = '49.00'.
    temp15-currencycode = `EUR`.
    INSERT temp15 INTO TABLE temp14.
    temp15-name = `Lovely Sound 5.1`.
    temp15-productid = `HT-1096`.
    temp15-category = `Accessories`.
    temp15-maincategory = `Computer Components`.
    temp15-suppliername = `Fasttech`.
    temp15-description = `5.1 Headset, 40 Hz-20 kHz, 3m cable`.
    temp15-width = `25`.
    temp15-depth = `17`.
    temp15-height = `19`.
    temp15-dimunit = `cm`.
    temp15-weightmeasure = `130`.
    temp15-weightunit = `G`.
    temp15-quantity = `18`.
    temp15-price = '39.00'.
    temp15-currencycode = `EUR`.
    INSERT temp15 INTO TABLE temp14.
    temp15-name = `Lovely Sound Stereo`.
    temp15-productid = `HT-1097`.
    temp15-category = `Accessories`.
    temp15-maincategory = `Computer Components`.
    temp15-suppliername = `Fasttech`.
    temp15-description = `5.1 Headset, 40 Hz-20 kHz, 1m cable`.
    temp15-width = `21.3`.
    temp15-depth = `2.4`.
    temp15-height = `19.7`.
    temp15-dimunit = `cm`.
    temp15-weightmeasure = `60`.
    temp15-weightunit = `G`.
    temp15-quantity = `21`.
    temp15-price = '29.00'.
    temp15-currencycode = `EUR`.
    INSERT temp15 INTO TABLE temp14.
    temp15-name = `Smart Office`.
    temp15-productid = `HT-1100`.
    temp15-category = `Software`.
    temp15-maincategory = `Software`.
    temp15-suppliername = `Technocom`.
    temp15-description = `Complete package, 1 User, Office Applications (word processing, spreadsheet, presentations)`.
    temp15-width = `15`.
    temp15-depth = `6.5`.
    temp15-height = `2.1`.
    temp15-dimunit = `cm`.
    temp15-weightmeasure = `1.2`.
    temp15-weightunit = `KG`.
    temp15-quantity = `25`.
    temp15-price = '89.90'.
    temp15-currencycode = `EUR`.
    INSERT temp15 INTO TABLE temp14.
    temp15-name = `Smart Design`.
    temp15-productid = `HT-1101`.
    temp15-category = `Software`.
    temp15-maincategory = `Software`.
    temp15-suppliername = `Technocom`.
    temp15-description = `Complete package, 1 User, Image editing, processing`.
    temp15-width = `14`.
    temp15-depth = `6.7`.
    temp15-height = `24`.
    temp15-dimunit = `cm`.
    temp15-weightmeasure = `0.8`.
    temp15-weightunit = `KG`.
    temp15-quantity = `26`.
    temp15-price = '79.90'.
    temp15-currencycode = `EUR`.
    INSERT temp15 INTO TABLE temp14.
    t_products = temp14.
    CLEAR temp16.
    temp16 = t_products.
    temp17-name = `Smart Network`.
    temp17-productid = `HT-1102`.
    temp17-category = `Software`.
    temp17-maincategory = `Software`.
    temp17-suppliername = `Technocom`.
    temp17-description = `Complete package, 1 User, Network Software Utilities, Useful Applications and Documentation`.
    temp17-width = `16`.
    temp17-depth = `6`.
    temp17-height = `27`.
    temp17-dimunit = `cm`.
    temp17-weightmeasure = `0.8`.
    temp17-weightunit = `KG`.
    temp17-quantity = `28`.
    temp17-price = '69.00'.
    temp17-currencycode = `EUR`.
    INSERT temp17 INTO TABLE temp16.
    temp17-name = `Smart Multimedia`.
    temp17-productid = `HT-1103`.
    temp17-category = `Software`.
    temp17-maincategory = `Software`.
    temp17-suppliername = `Technocom`.
    temp17-description = `Complete package, 1 User, different Multimedia applications, playing music, watching DVDs, only with this Smart package`.
    temp17-width = `11`.
    temp17-depth = `3.4`.
    temp17-height = `22`.
    temp17-dimunit = `cm`.
    temp17-weightmeasure = `0.8`.
    temp17-weightunit = `KG`.
    temp17-quantity = `9`.
    temp17-price = '77.00'.
    temp17-currencycode = `EUR`.
    INSERT temp17 INTO TABLE temp16.
    temp17-name = `Smart Games`.
    temp17-productid = `HT-1104`.
    temp17-category = `Software`.
    temp17-maincategory = `Software`.
    temp17-suppliername = `Technocom`.
    temp17-description = `Complete package, 1 User, various games for amusement, logic, action, jump&run`.
    temp17-width = `10`.
    temp17-depth = `3`.
    temp17-height = `30`.
    temp17-dimunit = `cm`.
    temp17-weightmeasure = `1.1`.
    temp17-weightunit = `KG`.
    temp17-quantity = `13`.
    temp17-price = '55.00'.
    temp17-currencycode = `EUR`.
    INSERT temp17 INTO TABLE temp16.
    temp17-name = `Smart Internet Antivirus`.
    temp17-productid = `HT-1105`.
    temp17-category = `Software`.
    temp17-maincategory = `Software`.
    temp17-suppliername = `Brainsoft`.
    temp17-description = `Complete package, 1 User, highly recommended for internet users as anti-virus protection`.
    temp17-width = `16`.
    temp17-depth = `4`.
    temp17-height = `21`.
    temp17-dimunit = `cm`.
    temp17-weightmeasure = `0.7`.
    temp17-weightunit = `KG`.
    temp17-quantity = `17`.
    temp17-price = '29.00'.
    temp17-currencycode = `EUR`.
    INSERT temp17 INTO TABLE temp16.
    temp17-name = `Smart Firewall`.
    temp17-productid = `HT-1106`.
    temp17-category = `Software`.
    temp17-maincategory = `Software`.
    temp17-suppliername = `Brainsoft`.
    temp17-description = `Complete package, 1 User, recommended for internet users, protect your PC against cyber-crime`.
    temp17-width = `17.9`.
    temp17-depth = `4.2`.
    temp17-height = `23.1`.
    temp17-dimunit = `cm`.
    temp17-weightmeasure = `0.9`.
    temp17-weightunit = `KG`.
    temp17-quantity = `19`.
    temp17-price = '34.00'.
    temp17-currencycode = `EUR`.
    INSERT temp17 INTO TABLE temp16.
    temp17-name = `Smart Money`.
    temp17-productid = `HT-1107`.
    temp17-category = `Software`.
    temp17-maincategory = `Software`.
    temp17-suppliername = `Brainsoft`.
    temp17-description = `Complete package, 1 User, bring your money in your mind, see what you have and what you want`.
    temp17-width = `12`.
    temp17-depth = `1.5`.
    temp17-height = `19`.
    temp17-dimunit = `cm`.
    temp17-weightmeasure = `0.5`.
    temp17-weightunit = `KG`.
    temp17-quantity = `18`.
    temp17-price = '29.90'.
    temp17-currencycode = `EUR`.
    INSERT temp17 INTO TABLE temp16.
    temp17-name = `PC Lock`.
    temp17-productid = `HT-1110`.
    temp17-category = `Computer System Accessories`.
    temp17-maincategory = `Computer Systems`.
    temp17-suppliername = `Red Point Stores`.
    temp17-description = `Robust 3m anti-burglary protection for your laptop computer`.
    temp17-width = `20`.
    temp17-depth = `8`.
    temp17-height = `4.3`.
    temp17-dimunit = `cm`.
    temp17-weightmeasure = `0.03`.
    temp17-weightunit = `KG`.
    temp17-quantity = `14`.
    temp17-price = '8.90'.
    temp17-currencycode = `EUR`.
    INSERT temp17 INTO TABLE temp16.
    temp17-name = `Notebook Lock`.
    temp17-productid = `HT-1111`.
    temp17-category = `Computer System Accessories`.
    temp17-maincategory = `Computer Systems`.
    temp17-suppliername = `Red Point Stores`.
    temp17-description = `Robust 1m anti-burglary protection for your desktop computer`.
    temp17-width = `31`.
    temp17-depth = `9`.
    temp17-height = `7`.
    temp17-dimunit = `cm`.
    temp17-weightmeasure = `0.02`.
    temp17-weightunit = `KG`.
    temp17-quantity = `20`.
    temp17-price = '6.90'.
    temp17-currencycode = `EUR`.
    INSERT temp17 INTO TABLE temp16.
    temp17-name = `Web cam reality`.
    temp17-productid = `HT-1112`.
    temp17-category = `Computer System Accessories`.
    temp17-maincategory = `Computer Systems`.
    temp17-suppliername = `Red Point Stores`.
    temp17-description = `Color webcam, color, High-Speed USB`.
    temp17-width = `9`.
    temp17-depth = `8.2`.
    temp17-height = `1.3`.
    temp17-dimunit = `cm`.
    temp17-weightmeasure = `0.075`.
    temp17-weightunit = `KG`.
    temp17-quantity = `27`.
    temp17-price = '39.00'.
    temp17-currencycode = `EUR`.
    INSERT temp17 INTO TABLE temp16.
    temp17-name = `Screen clean`.
    temp17-productid = `HT-1113`.
    temp17-category = `Computer System Accessories`.
    temp17-maincategory = `Computer Systems`.
    temp17-suppliername = `Red Point Stores`.
    temp17-description = `10 separately packed screen wipes`.
    temp17-width = `2`.
    temp17-depth = `2`.
    temp17-height = `0.1`.
    temp17-dimunit = `cm`.
    temp17-weightmeasure = `0.05`.
    temp17-weightunit = `KG`.
    temp17-quantity = `17`.
    temp17-price = '2.30'.
    temp17-currencycode = `EUR`.
    INSERT temp17 INTO TABLE temp16.
    temp17-name = `Fabric bag professional`.
    temp17-productid = `HT-1114`.
    temp17-category = `Computer System Accessories`.
    temp17-maincategory = `Computer Systems`.
    temp17-suppliername = `Red Point Stores`.
    temp17-description = `Notebook bag, plenty of room for stationery and writing materials`.
    temp17-width = `42`.
    temp17-depth = `32`.
    temp17-height = `7`.
    temp17-dimunit = `cm`.
    temp17-weightmeasure = `1.8`.
    temp17-weightunit = `KG`.
    temp17-quantity = `14`.
    temp17-price = '31.00'.
    temp17-currencycode = `EUR`.
    INSERT temp17 INTO TABLE temp16.
    temp17-name = `Wireless DSL Router`.
    temp17-productid = `HT-1115`.
    temp17-category = `Telecommunications`.
    temp17-maincategory = `Computer Components`.
    temp17-suppliername = `Red Point Stores`.
    temp17-description = `Wireless DSL Router (available in blue, black and silver)`.
    temp17-width = `19.3`.
    temp17-depth = `18`.
    temp17-height = `5`.
    temp17-dimunit = `cm`.
    temp17-weightmeasure = `0.45`.
    temp17-weightunit = `KG`.
    temp17-quantity = `16`.
    temp17-price = '49.00'.
    temp17-currencycode = `EUR`.
    INSERT temp17 INTO TABLE temp16.
    temp17-name = `Wireless DSL Router / Repeater`.
    temp17-productid = `HT-1116`.
    temp17-category = `Telecommunications`.
    temp17-maincategory = `Computer Components`.
    temp17-suppliername = `Red Point Stores`.
    temp17-description = `Wireless DSL Router / Repeater (available in blue, black and silver)`.
    temp17-width = `19.3`.
    temp17-depth = `18`.
    temp17-height = `5`.
    temp17-dimunit = `cm`.
    temp17-weightmeasure = `0.45`.
    temp17-weightunit = `KG`.
    temp17-quantity = `12`.
    temp17-price = '59.00'.
    temp17-currencycode = `EUR`.
    INSERT temp17 INTO TABLE temp16.
    temp17-name = `Wireless DSL Router / Repeater and Print Server`.
    temp17-productid = `HT-1117`.
    temp17-category = `Telecommunications`.
    temp17-maincategory = `Computer Components`.
    temp17-suppliername = `Technocom`.
    temp17-description = `Wireless DSL Router / Repeater and Print Server (available in blue, black and silver)`.
    temp17-width = `19.3`.
    temp17-depth = `18`.
    temp17-height = `5`.
    temp17-dimunit = `cm`.
    temp17-weightmeasure = `0.45`.
    temp17-weightunit = `KG`.
    temp17-quantity = `12`.
    temp17-price = '69.00'.
    temp17-currencycode = `EUR`.
    INSERT temp17 INTO TABLE temp16.
    temp17-name = `USB Stick`.
    temp17-productid = `HT-1118`.
    temp17-category = `Computer System Accessories`.
    temp17-maincategory = `Computer Systems`.
    temp17-suppliername = `Technocom`.
    temp17-description = `USB 2.0 High-Speed 64 GB`.
    temp17-width = `1.5`.
    temp17-depth = `8.7`.
    temp17-height = `1.2`.
    temp17-dimunit = `cm`.
    temp17-weightmeasure = `0.015`.
    temp17-weightunit = `KG`.
    temp17-quantity = `14`.
    temp17-price = '35.00'.
    temp17-currencycode = `EUR`.
    INSERT temp17 INTO TABLE temp16.
    temp17-name = `Travel Adapter`.
    temp17-productid = `HT-1119`.
    temp17-category = `Accessories`.
    temp17-maincategory = `Computer Systems`.
    temp17-suppliername = `Titanium`.
    temp17-description = `Universal Travel Adapter`.
    temp17-width = `2`.
    temp17-depth = `3.1`.
    temp17-height = `3.9`.
    temp17-dimunit = `cm`.
    temp17-weightmeasure = `88`.
    temp17-weightunit = `G`.
    temp17-quantity = `10`.
    temp17-price = '79.00'.
    temp17-currencycode = `EUR`.
    INSERT temp17 INTO TABLE temp16.
    temp17-name = `Cordless Bluetooth Keyboard, english international`.
    temp17-productid = `HT-1120`.
    temp17-category = `Keyboards`.
    temp17-maincategory = `Computer Components`.
    temp17-suppliername = `Technocom`.
    temp17-description = `Cordless Bluetooth Keyboard with English keys`.
    temp17-width = `51.4`.
    temp17-depth = `23`.
    temp17-height = `4`.
    temp17-dimunit = `cm`.
    temp17-weightmeasure = `1`.
    temp17-weightunit = `KG`.
    temp17-quantity = `13`.
    temp17-price = '29.00'.
    temp17-currencycode = `EUR`.
    INSERT temp17 INTO TABLE temp16.
    temp17-name = `Flat XXL`.
    temp17-productid = `HT-1137`.
    temp17-category = `Flat Screen Monitors`.
    temp17-maincategory = `Computer Components`.
    temp17-suppliername = `Technocom`.
    temp17-description = `Optimum Hi-Resolution max. 2048 × 1536 @ 85Hz, Dot Pitch: 0.24mm`.
    temp17-width = `54`.
    temp17-depth = `22`.
    temp17-height = `38`.
    temp17-dimunit = `cm`.
    temp17-weightmeasure = `18`.
    temp17-weightunit = `KG`.
    temp17-quantity = `10`.
    temp17-price = '1430.00'.
    temp17-currencycode = `EUR`.
    INSERT temp17 INTO TABLE temp16.
    temp17-name = `Pocket Mouse`.
    temp17-productid = `HT-1138`.
    temp17-category = `Mice`.
    temp17-maincategory = `Computer Components`.
    temp17-suppliername = `Technocom`.
    temp17-description = `Portable pocket Mouse with retracting cord`.
    temp17-width = `0.3`.
    temp17-depth = `0.5`.
    temp17-height = `1`.
    temp17-dimunit = `cm`.
    temp17-weightmeasure = `0.02`.
    temp17-weightunit = `KG`.
    temp17-quantity = `20`.
    temp17-price = '23.00'.
    temp17-currencycode = `EUR`.
    INSERT temp17 INTO TABLE temp16.
    temp17-name = `PC Power Station`.
    temp17-productid = `HT-1210`.
    temp17-category = `PCs`.
    temp17-maincategory = `Computer Systems`.
    temp17-suppliername = `Technocom`.
    temp17-description = `PC Power Station with 3,4 Ghz quad-core, 32 GB DDR3 SDRAM, feels like Available PC, Windows 8 Pro`.
    temp17-width = `28`.
    temp17-depth = `31`.
    temp17-height = `43`.
    temp17-dimunit = `cm`.
    temp17-weightmeasure = `2.3`.
    temp17-weightunit = `KG`.
    temp17-quantity = `22`.
    temp17-price = '2399.00'.
    temp17-currencycode = `EUR`.
    INSERT temp17 INTO TABLE temp16.
    temp17-name = `Astro Laptop 1516`.
    temp17-productid = `HT-1251`.
    temp17-category = `Laptops`.
    temp17-maincategory = `Computer Systems`.
    temp17-suppliername = `Ultrasonic United`.
    temp17-description = `Flexible Laptop with 2,5 GHz Quad Core, 15" HD TN, 16 GB DDR SDRAM, 256 GB SSD, Windows 10 Pro`.
    temp17-width = `30`.
    temp17-depth = `18`.
    temp17-height = `3`.
    temp17-dimunit = `cm`.
    temp17-weightmeasure = `4.2`.
    temp17-weightunit = `KG`.
    temp17-quantity = `23`.
    temp17-price = '989.00'.
    temp17-currencycode = `EUR`.
    INSERT temp17 INTO TABLE temp16.
    temp17-name = `Astro Phone 6`.
    temp17-productid = `HT-1252`.
    temp17-category = `Smartphones and Tablets`.
    temp17-maincategory = `Smartphones & Tablets`.
    temp17-suppliername = `Ultrasonic United`.
    temp17-description = `6 inch 1280x800 HD display (216 ppi), Quad-core processor, 8 GB internal storage (actual formatted capacity will be less), 3050 mAh battery (Up to 8 hours of active use), grey or black`.
    temp17-width = `8`.
    temp17-depth = `6`.
    temp17-height = `1.5`.
    temp17-dimunit = `cm`.
    temp17-weightmeasure = `0.75`.
    temp17-weightunit = `KG`.
    temp17-quantity = `28`.
    temp17-price = '649.00'.
    temp17-currencycode = `EUR`.
    INSERT temp17 INTO TABLE temp16.
    temp17-name = `Benda Laptop 1408`.
    temp17-productid = `HT-1253`.
    temp17-category = `Laptops`.
    temp17-maincategory = `Computer Systems`.
    temp17-suppliername = `Ultrasonic United`.
    temp17-description = `Flexible Laptop with 2,5 GHz Dual Core, 14" HD+ TN, 8 GB DDR SDRAM, 324 GB SSD, Windows 10 Pro`.
    temp17-width = `30`.
    temp17-depth = `18`.
    temp17-height = `3`.
    temp17-dimunit = `cm`.
    temp17-weightmeasure = `4.2`.
    temp17-weightunit = `KG`.
    temp17-quantity = `27`.
    temp17-price = '976.00'.
    temp17-currencycode = `EUR`.
    INSERT temp17 INTO TABLE temp16.
    temp17-name = `Bending Screen 21HD`.
    temp17-productid = `HT-1254`.
    temp17-category = `Flat Screens`.
    temp17-maincategory = `Computer Components`.
    temp17-suppliername = `Ultrasonic United`.
    temp17-description = `Optimum Hi-Resolution Widescreen max. 1920 x 1080 @ 85Hz, Dot Pitch: 0.27mm, HDMI, Discontinued-Sub`.
    temp17-width = `37`.
    temp17-depth = `12`.
    temp17-height = `36`.
    temp17-dimunit = `cm`.
    temp17-weightmeasure = `15`.
    temp17-weightunit = `KG`.
    temp17-quantity = `23`.
    temp17-price = '250.00'.
    temp17-currencycode = `EUR`.
    INSERT temp17 INTO TABLE temp16.
    temp17-name = `Broad Screen 22HD`.
    temp17-productid = `HT-1255`.
    temp17-category = `Flat Screens`.
    temp17-maincategory = `Computer Components`.
    temp17-suppliername = `Ultrasonic United`.
    temp17-description = `Optimum Hi-Resolution Widescreen max. 2048 x 1080 @ 85Hz, Dot Pitch: 0.27mm, HDMI, Discontinued-Sub`.
    temp17-width = `39`.
    temp17-depth = `12`.
    temp17-height = `38`.
    temp17-dimunit = `cm`.
    temp17-weightmeasure = `16`.
    temp17-weightunit = `KG`.
    temp17-quantity = `5`.
    temp17-price = '270.00'.
    temp17-currencycode = `EUR`.
    INSERT temp17 INTO TABLE temp16.
    temp17-name = `Cerdik Phone 7`.
    temp17-productid = `HT-1256`.
    temp17-category = `Smartphones and Tablets`.
    temp17-maincategory = `Smartphones & Tablets`.
    temp17-suppliername = `Ultrasonic United`.
    temp17-description = `7 inch 1280x800 HD display (216 ppi), Quad-core processor, 16 GB internal storage (actual formatted capacity will be less), 4325 mAh battery (Up to 8 hours of active use), white or black`.
    temp17-width = `9`.
    temp17-depth = `15`.
    temp17-height = `1.5`.
    temp17-dimunit = `cm`.
    temp17-weightmeasure = `0.75`.
    temp17-weightunit = `KG`.
    temp17-quantity = `19`.
    temp17-price = '549.00'.
    temp17-currencycode = `EUR`.
    INSERT temp17 INTO TABLE temp16.
    temp17-name = `Cepat Tablet 10.5`.
    temp17-productid = `HT-1257`.
    temp17-category = `Smartphones and Tablets`.
    temp17-maincategory = `Smartphones & Tablets`.
    temp17-suppliername = `Ultrasonic United`.
    temp17-description = `10.5-inch Multitouch HD Screen (1280 x 800), 16GB Internal Memory, Wireless N Wi-Fi; Bluetooth, GPS Enabled, 1GHz Dual-Core Processor`.
    temp17-width = `48`.
    temp17-depth = `31`.
    temp17-height = `4.5`.
    temp17-dimunit = `cm`.
    temp17-weightmeasure = `2.8`.
    temp17-weightunit = `KG`.
    temp17-quantity = `17`.
    temp17-price = '549.00'.
    temp17-currencycode = `EUR`.
    INSERT temp17 INTO TABLE temp16.
    temp17-name = `Cepat Tablet 8`.
    temp17-productid = `HT-1258`.
    temp17-category = `Smartphones and Tablets`.
    temp17-maincategory = `Smartphones & Tablets`.
    temp17-suppliername = `Ultrasonic United`.
    temp17-description = `8-inch Multitouch HD Screen (2000 x 1500) 32GB Internal Memory, Wireless N Wi-Fi, Bluetooth, GPS Enabled, 1.5 GHz Quad-Core Processor`.
    temp17-width = `38`.
    temp17-depth = `21`.
    temp17-height = `3.5`.
    temp17-dimunit = `cm`.
    temp17-weightmeasure = `2.5`.
    temp17-weightunit = `KG`.
    temp17-quantity = `24`.
    temp17-price = '529.00'.
    temp17-currencycode = `EUR`.
    INSERT temp17 INTO TABLE temp16.
    temp17-name = `Server Basic`.
    temp17-productid = `HT-1500`.
    temp17-category = `Servers`.
    temp17-maincategory = `Computer Systems`.
    temp17-suppliername = `Technocom`.
    temp17-description = `Dual socket, quad-core processing server with 1333 MHz Front Side Bus with 10Gb connectivity`.
    temp17-width = `34`.
    temp17-depth = `35`.
    temp17-height = `23`.
    temp17-dimunit = `cm`.
    temp17-weightmeasure = `18`.
    temp17-weightunit = `KG`.
    temp17-quantity = `24`.
    temp17-price = '5000.00'.
    temp17-currencycode = `EUR`.
    INSERT temp17 INTO TABLE temp16.
    temp17-name = `Server Professional`.
    temp17-productid = `HT-1501`.
    temp17-category = `Servers`.
    temp17-maincategory = `Computer Systems`.
    temp17-suppliername = `Technocom`.
    temp17-description = `Dual socket, quad-core processing server with 1644 MHz Front Side Bus with 10Gb connectivity`.
    temp17-width = `29`.
    temp17-depth = `30`.
    temp17-height = `27`.
    temp17-dimunit = `cm`.
    temp17-weightmeasure = `25`.
    temp17-weightunit = `KG`.
    temp17-quantity = `26`.
    temp17-price = '15000.00'.
    temp17-currencycode = `EUR`.
    INSERT temp17 INTO TABLE temp16.
    temp17-name = `Server Power Pro`.
    temp17-productid = `HT-1502`.
    temp17-category = `Servers`.
    temp17-maincategory = `Computer Systems`.
    temp17-suppliername = `Technocom`.
    temp17-description = `Dual socket, quad-core processing server with 1644 MHz Front Side Bus with 100Gb connectivity`.
    temp17-width = `22`.
    temp17-depth = `27.3`.
    temp17-height = `37`.
    temp17-dimunit = `cm`.
    temp17-weightmeasure = `35`.
    temp17-weightunit = `KG`.
    temp17-quantity = `34`.
    temp17-price = '25000.00'.
    temp17-currencycode = `EUR`.
    INSERT temp17 INTO TABLE temp16.
    temp17-name = `Family PC Basic`.
    temp17-productid = `HT-1600`.
    temp17-category = `Desktop Computers`.
    temp17-maincategory = `Computer Systems`.
    temp17-suppliername = `Titanium`.
    temp17-description = `2,8 Ghz dual core, 4 GB DDR3 SDRAM, 500 GB Hard Disc, Graphic Card: Proctra X, Windows 8`.
    temp17-width = `21.4`.
    temp17-depth = `29`.
    temp17-height = `38`.
    temp17-dimunit = `cm`.
    temp17-weightmeasure = `4.8`.
    temp17-weightunit = `KG`.
    temp17-quantity = `10`.
    temp17-price = '600.00'.
    temp17-currencycode = `EUR`.
    INSERT temp17 INTO TABLE temp16.
    temp17-name = `Family PC Pro`.
    temp17-productid = `HT-1601`.
    temp17-category = `Desktop Computers`.
    temp17-maincategory = `Computer Systems`.
    temp17-suppliername = `Titanium`.
    temp17-description = `2,8 Ghz dual core, 4 GB DDR3 SDRAM, 1000 GB Hard Disc, Graphic Card: Gladiator MX, Windows 8`.
    temp17-width = `25`.
    temp17-depth = `31.7`.
    temp17-height = `40.2`.
    temp17-dimunit = `cm`.
    temp17-weightmeasure = `5.3`.
    temp17-weightunit = `KG`.
    temp17-quantity = `20`.
    temp17-price = '900.00'.
    temp17-currencycode = `EUR`.
    INSERT temp17 INTO TABLE temp16.
    temp17-name = `Gaming Monster`.
    temp17-productid = `HT-1602`.
    temp17-category = `Desktop Computers`.
    temp17-maincategory = `Computer Systems`.
    temp17-suppliername = `Titanium`.
    temp17-description = `3,4 Ghz quad core, 8 GB DDR3 SDRAM, 2000 GB Hard Disc, Graphic Card: Gladiator MX, Windows 8`.
    temp17-width = `26.5`.
    temp17-depth = `34`.
    temp17-height = `47`.
    temp17-dimunit = `cm`.
    temp17-weightmeasure = `5.9`.
    temp17-weightunit = `KG`.
    temp17-quantity = `24`.
    temp17-price = '1200.00'.
    temp17-currencycode = `EUR`.
    INSERT temp17 INTO TABLE temp16.
    temp17-name = `Gaming Monster Pro`.
    temp17-productid = `HT-1603`.
    temp17-category = `Desktop Computers`.
    temp17-maincategory = `Computer Systems`.
    temp17-suppliername = `Titanium`.
    temp17-description = `3,4 Ghz quad core, 16 GB DDR3 SDRAM, 4000 GB Hard Disc, Graphic Card: Hurricane GX, Windows 8`.
    temp17-width = `27`.
    temp17-depth = `28`.
    temp17-height = `42`.
    temp17-dimunit = `cm`.
    temp17-weightmeasure = `6.8`.
    temp17-weightunit = `KG`.
    temp17-quantity = `25`.
    temp17-price = '1700.00'.
    temp17-currencycode = `EUR`.
    INSERT temp17 INTO TABLE temp16.
    temp17-name = `7" Widescreen Portable DVD Player w MP3`.
    temp17-productid = `HT-2000`.
    temp17-category = `Accessories`.
    temp17-maincategory = `TV, Video & HiFi`.
    temp17-suppliername = `Titanium`.
    temp17-description = `7" LCD Screen, storage battery holds up to 6 hours!`.
    temp17-width = `21.4`.
    temp17-depth = `19`.
    temp17-height = `27.6`.
    temp17-dimunit = `cm`.
    temp17-weightmeasure = `0.79`.
    temp17-weightunit = `KG`.
    temp17-quantity = `20`.
    temp17-price = '249.99'.
    temp17-currencycode = `EUR`.
    INSERT temp17 INTO TABLE temp16.
    temp17-name = `10" Portable DVD player`.
    temp17-productid = `HT-2001`.
    temp17-category = `Accessories`.
    temp17-maincategory = `TV, Video & HiFi`.
    temp17-suppliername = `Titanium`.
    temp17-description = `10" LCD Screen, storage battery holds up to 8 hours`.
    temp17-width = `24`.
    temp17-depth = `19.5`.
    temp17-height = `29`.
    temp17-dimunit = `cm`.
    temp17-weightmeasure = `0.84`.
    temp17-weightunit = `KG`.
    temp17-quantity = `21`.
    temp17-price = '449.99'.
    temp17-currencycode = `EUR`.
    INSERT temp17 INTO TABLE temp16.
    temp17-name = `Portable DVD Player with 9" LCD Monitor`.
    temp17-productid = `HT-2002`.
    temp17-category = `Accessories`.
    temp17-maincategory = `TV, Video & HiFi`.
    temp17-suppliername = `Technocom`.
    temp17-description = `9" LCD Screen, storage holds up to 8 hours, 2 speakers included`.
    temp17-width = `21`.
    temp17-depth = `16.5`.
    temp17-height = `14`.
    temp17-dimunit = `cm`.
    temp17-weightmeasure = `0.72`.
    temp17-weightunit = `KG`.
    temp17-quantity = `50`.
    temp17-price = '853.99'.
    temp17-currencycode = `EUR`.
    INSERT temp17 INTO TABLE temp16.
    temp17-name = `CD/DVD case: 264 sleeves`.
    temp17-productid = `HT-2025`.
    temp17-category = `Accessories`.
    temp17-maincategory = `Computer Systems`.
    temp17-suppliername = `Titanium`.
    temp17-description = `Organizer and protective case for 264 CDs and DVDs`.
    temp17-width = `13`.
    temp17-depth = `13`.
    temp17-height = `20`.
    temp17-dimunit = `cm`.
    temp17-weightmeasure = `0.65`.
    temp17-weightunit = `KG`.
    temp17-quantity = `26`.
    temp17-price = '44.99'.
    temp17-currencycode = `EUR`.
    INSERT temp17 INTO TABLE temp16.
    temp17-name = `Audio/Video Cable Kit - 4m`.
    temp17-productid = `HT-2026`.
    temp17-category = `Accessories`.
    temp17-maincategory = `Computer Systems`.
    temp17-suppliername = `Titanium`.
    temp17-description = `Quality cables for notebooks and projectors`.
    temp17-width = `21`.
    temp17-depth = `10.2`.
    temp17-height = `13`.
    temp17-dimunit = `cm`.
    temp17-weightmeasure = `0.2`.
    temp17-weightunit = `KG`.
    temp17-quantity = `16`.
    temp17-price = '29.99'.
    temp17-currencycode = `EUR`.
    INSERT temp17 INTO TABLE temp16.
    temp17-name = `Removable CD/DVD Laser Labels`.
    temp17-productid = `HT-2027`.
    temp17-category = `Accessories`.
    temp17-maincategory = `Computer Systems`.
    temp17-suppliername = `Titanium`.
    temp17-description = `Removable jewel case labels, zero residues (100)`.
    temp17-width = `5.5`.
    temp17-depth = `2`.
    temp17-height = `2`.
    temp17-dimunit = `cm`.
    temp17-weightmeasure = `0.15`.
    temp17-weightunit = `KG`.
    temp17-quantity = `25`.
    temp17-price = '8.99'.
    temp17-currencycode = `EUR`.
    INSERT temp17 INTO TABLE temp16.
    temp17-name = `Beam Breaker B-1`.
    temp17-productid = `HT-6100`.
    temp17-category = `Accessories`.
    temp17-maincategory = `TV, Video & HiFi`.
    temp17-suppliername = `Titanium`.
    temp17-description = `720p, DLP Projector max. 8,45 Meter, 2D`.
    temp17-width = `30.4`.
    temp17-depth = `23.1`.
    temp17-height = `23`.
    temp17-dimunit = `cm`.
    temp17-weightmeasure = `1.7`.
    temp17-weightunit = `KG`.
    temp17-quantity = `32`.
    temp17-price = '469.00'.
    temp17-currencycode = `EUR`.
    INSERT temp17 INTO TABLE temp16.
    temp17-name = `Beam Breaker B-2`.
    temp17-productid = `HT-6101`.
    temp17-category = `Accessories`.
    temp17-maincategory = `TV, Video & HiFi`.
    temp17-suppliername = `Technocom`.
    temp17-description = `1080p, DLP max.9,34 Meter, 2D-ready`.
    temp17-width = `30.4`.
    temp17-depth = `23.1`.
    temp17-height = `23`.
    temp17-dimunit = `cm`.
    temp17-weightmeasure = `2`.
    temp17-weightunit = `KG`.
    temp17-quantity = `18`.
    temp17-price = '679.00'.
    temp17-currencycode = `EUR`.
    INSERT temp17 INTO TABLE temp16.
    temp17-name = `Beam Breaker B-3`.
    temp17-productid = `HT-6102`.
    temp17-category = `Accessories`.
    temp17-maincategory = `TV, Video & HiFi`.
    temp17-suppliername = `Technocom`.
    temp17-description = `1080p, DLP max. 12,3 Meter, 3D-ready`.
    temp17-width = `30.4`.
    temp17-depth = `23.1`.
    temp17-height = `23`.
    temp17-dimunit = `cm`.
    temp17-weightmeasure = `2.5`.
    temp17-weightunit = `KG`.
    temp17-quantity = `16`.
    temp17-price = '889.00'.
    temp17-currencycode = `EUR`.
    INSERT temp17 INTO TABLE temp16.
    temp17-name = `Play Movie`.
    temp17-productid = `HT-6110`.
    temp17-category = `Accessories`.
    temp17-maincategory = `TV, Video & HiFi`.
    temp17-suppliername = `Fasttech`.
    temp17-description = `CD-RW, DVD+R/RW, DVD-R/RW, MPEG 2 (Video-DVD), MPEG 4, VCD, SVCD, DivX, Xvid`.
    temp17-width = `37`.
    temp17-depth = `24`.
    temp17-height = `6`.
    temp17-dimunit = `cm`.
    temp17-weightmeasure = `2.4`.
    temp17-weightunit = `KG`.
    temp17-quantity = `15`.
    temp17-price = '130.00'.
    temp17-currencycode = `EUR`.
    INSERT temp17 INTO TABLE temp16.
    temp17-name = `Record Movie`.
    temp17-productid = `HT-6111`.
    temp17-category = `Accessories`.
    temp17-maincategory = `TV, Video & HiFi`.
    temp17-suppliername = `Fasttech`.
    temp17-description = `160 GB HDD, CD-RW, DVD+R/RW, DVD-R/RW, MPEG 2 (Video-DVD), MPEG 4, VCD, SVCD, DivX, Xvid`.
    temp17-width = `38`.
    temp17-depth = `26`.
    temp17-height = `6.2`.
    temp17-dimunit = `cm`.
    temp17-weightmeasure = `3.1`.
    temp17-weightunit = `KG`.
    temp17-quantity = `24`.
    temp17-price = '288.00'.
    temp17-currencycode = `EUR`.
    INSERT temp17 INTO TABLE temp16.
    temp17-name = `ITelo MusicStick`.
    temp17-productid = `HT-6120`.
    temp17-category = `Accessories`.
    temp17-maincategory = `TV, Video & HiFi`.
    temp17-suppliername = `Fasttech`.
    temp17-description = `64 GB USB Music-on-Available-Stick`.
    temp17-width = `1.5`.
    temp17-depth = `6`.
    temp17-height = `1`.
    temp17-dimunit = `cm`.
    temp17-weightmeasure = `134`.
    temp17-weightunit = `G`.
    temp17-quantity = `15`.
    temp17-price = '45.00'.
    temp17-currencycode = `EUR`.
    INSERT temp17 INTO TABLE temp16.
    temp17-name = `ITelo Jog-Mate`.
    temp17-productid = `HT-6121`.
    temp17-category = `Accessories`.
    temp17-maincategory = `TV, Video & HiFi`.
    temp17-suppliername = `Fasttech`.
    temp17-description = `ITelo Jog-Mate 64 GB HDD and Color Display, can play movies`.
    temp17-width = `5.1`.
    temp17-depth = `8`.
    temp17-height = `9.2`.
    temp17-dimunit = `cm`.
    temp17-weightmeasure = `134`.
    temp17-weightunit = `G`.
    temp17-quantity = `24`.
    temp17-price = '63.00'.
    temp17-currencycode = `EUR`.
    INSERT temp17 INTO TABLE temp16.
    temp17-name = `Power Pro Player 40`.
    temp17-productid = `HT-6122`.
    temp17-category = `Accessories`.
    temp17-maincategory = `TV, Video & HiFi`.
    temp17-suppliername = `Fasttech`.
    temp17-description = `MP3-Player with 40 GB HDD and Color Display, can play movies`.
    temp17-width = `5.1`.
    temp17-depth = `8`.
    temp17-height = `9.2`.
    temp17-dimunit = `cm`.
    temp17-weightmeasure = `266`.
    temp17-weightunit = `G`.
    temp17-quantity = `23`.
    temp17-price = '167.00'.
    temp17-currencycode = `EUR`.
    INSERT temp17 INTO TABLE temp16.
    temp17-name = `Power Pro Player 80`.
    temp17-productid = `HT-6123`.
    temp17-category = `Accessories`.
    temp17-maincategory = `TV, Video & HiFi`.
    temp17-suppliername = `Fasttech`.
    temp17-description = `MP3-Player with 80 GB SSD and Color Display, can play movies`.
    temp17-width = `4`.
    temp17-depth = `6`.
    temp17-height = `0.8`.
    temp17-dimunit = `cm`.
    temp17-weightmeasure = `267`.
    temp17-weightunit = `G`.
    temp17-quantity = `13`.
    temp17-price = '299.00'.
    temp17-currencycode = `EUR`.
    INSERT temp17 INTO TABLE temp16.
    temp17-name = `Flat Watch HD32`.
    temp17-productid = `HT-6130`.
    temp17-category = `Flat Screen TVs`.
    temp17-maincategory = `TV, Video & HiFi`.
    temp17-suppliername = `Very Best Screens`.
    temp17-description = `32-inch, 1366x768 Pixel, 16:9, HDTV ready`.
    temp17-width = `78`.
    temp17-depth = `22.1`.
    temp17-height = `55`.
    temp17-dimunit = `cm`.
    temp17-weightmeasure = `2.6`.
    temp17-weightunit = `KG`.
    temp17-quantity = `16`.
    temp17-price = '1459.00'.
    temp17-currencycode = `EUR`.
    INSERT temp17 INTO TABLE temp16.
    t_products = temp16.
    CLEAR temp18.
    temp18 = t_products.
    temp19-name = `Flat Watch HD37`.
    temp19-productid = `HT-6131`.
    temp19-category = `Flat Screen TVs`.
    temp19-maincategory = `TV, Video & HiFi`.
    temp19-suppliername = `Very Best Screens`.
    temp19-description = `37-inch, 1366x768 Pixel, 16:9, HDTV ready`.
    temp19-width = `99.1`.
    temp19-depth = `26`.
    temp19-height = `61`.
    temp19-dimunit = `cm`.
    temp19-weightmeasure = `2.2`.
    temp19-weightunit = `KG`.
    temp19-quantity = `14`.
    temp19-price = '1199.00'.
    temp19-currencycode = `EUR`.
    INSERT temp19 INTO TABLE temp18.
    temp19-name = `Flat Watch HD41`.
    temp19-productid = `HT-6132`.
    temp19-category = `Flat Screen TVs`.
    temp19-maincategory = `TV, Video & HiFi`.
    temp19-suppliername = `Very Best Screens`.
    temp19-description = `41-inch, 1366x768 Pixel, 16:9, HDTV ready`.
    temp19-width = `128`.
    temp19-depth = `23`.
    temp19-height = `79.1`.
    temp19-dimunit = `cm`.
    temp19-weightmeasure = `1.8`.
    temp19-weightunit = `KG`.
    temp19-quantity = `13`.
    temp19-price = '899.00'.
    temp19-currencycode = `EUR`.
    INSERT temp19 INTO TABLE temp18.
    temp19-name = `Copperberry`.
    temp19-productid = `HT-7000`.
    temp19-category = `Accessories`.
    temp19-maincategory = `Computer Components`.
    temp19-suppliername = `Fasttech`.
    temp19-description = `Our new multifunctional Handheld with phone function in copper`.
    temp19-width = `8.1`.
    temp19-depth = `13`.
    temp19-height = `12.1`.
    temp19-dimunit = `cm`.
    temp19-weightmeasure = `0.5`.
    temp19-weightunit = `KG`.
    temp19-quantity = `5`.
    temp19-price = '549.00'.
    temp19-currencycode = `EUR`.
    INSERT temp19 INTO TABLE temp18.
    temp19-name = `Silverberry`.
    temp19-productid = `HT-7010`.
    temp19-category = `Accessories`.
    temp19-maincategory = `Computer Components`.
    temp19-suppliername = `Fasttech`.
    temp19-description = `Our new multifunctional Handheld with phone function in silver`.
    temp19-width = `8.1`.
    temp19-depth = `13`.
    temp19-height = `12.1`.
    temp19-dimunit = `cm`.
    temp19-weightmeasure = `0.5`.
    temp19-weightunit = `KG`.
    temp19-quantity = `9`.
    temp19-price = '549.00'.
    temp19-currencycode = `EUR`.
    INSERT temp19 INTO TABLE temp18.
    temp19-name = `Goldberry`.
    temp19-productid = `HT-7020`.
    temp19-category = `Accessories`.
    temp19-maincategory = `Computer Components`.
    temp19-suppliername = `Fasttech`.
    temp19-description = `Our new multifunctional Handheld with phone function in gold`.
    temp19-width = `8.1`.
    temp19-depth = `13`.
    temp19-height = `12.1`.
    temp19-dimunit = `cm`.
    temp19-weightmeasure = `0.5`.
    temp19-weightunit = `KG`.
    temp19-quantity = `11`.
    temp19-price = '549.00'.
    temp19-currencycode = `EUR`.
    INSERT temp19 INTO TABLE temp18.
    temp19-name = `Platinberry`.
    temp19-productid = `HT-7030`.
    temp19-category = `Accessories`.
    temp19-maincategory = `Computer Components`.
    temp19-suppliername = `Fasttech`.
    temp19-description = `Our new multifunctional Handheld with phone function in platinum`.
    temp19-width = `8.1`.
    temp19-depth = `13`.
    temp19-height = `12.1`.
    temp19-dimunit = `cm`.
    temp19-weightmeasure = `0.5`.
    temp19-weightunit = `KG`.
    temp19-quantity = `12`.
    temp19-price = '549.00'.
    temp19-currencycode = `EUR`.
    INSERT temp19 INTO TABLE temp18.
    temp19-name = `ITelO FlexTop I4000`.
    temp19-productid = `HT-8000`.
    temp19-category = `Laptops`.
    temp19-maincategory = `Computer Systems`.
    temp19-suppliername = `Titanium`.
    temp19-description = `Notebook with 2,80 GHz dual core, 4 GB DDR3 SDRAM, 500 GB Hard Disc, Windows 8`.
    temp19-width = `31`.
    temp19-depth = `19`.
    temp19-height = `3.1`.
    temp19-dimunit = `cm`.
    temp19-weightmeasure = `4`.
    temp19-weightunit = `KG`.
    temp19-quantity = `11`.
    temp19-price = '799.00'.
    temp19-currencycode = `EUR`.
    INSERT temp19 INTO TABLE temp18.
    temp19-name = `ITelO FlexTop I6300c`.
    temp19-productid = `HT-8001`.
    temp19-category = `Laptops`.
    temp19-maincategory = `Computer Systems`.
    temp19-suppliername = `Titanium`.
    temp19-description = `Notebook with 2,80 GHz dual core, 8 GB DDR3 SDRAM, 500 GB Hard Disc, Windows 8`.
    temp19-width = `32`.
    temp19-depth = `20`.
    temp19-height = `3.4`.
    temp19-dimunit = `cm`.
    temp19-weightmeasure = `4.2`.
    temp19-weightunit = `KG`.
    temp19-quantity = `20`.
    temp19-price = '799.00'.
    temp19-currencycode = `EUR`.
    INSERT temp19 INTO TABLE temp18.
    temp19-name = `ITelO FlexTop I9100`.
    temp19-productid = `HT-8002`.
    temp19-category = `Laptops`.
    temp19-maincategory = `Computer Systems`.
    temp19-suppliername = `Titanium`.
    temp19-description = `Notebook with 2,80 GHz quad core, 4 GB DDR3 SDRAM, 1000 GB Hard Disc, Windows 8`.
    temp19-width = `38`.
    temp19-depth = `21`.
    temp19-height = `4.1`.
    temp19-dimunit = `cm`.
    temp19-weightmeasure = `3.5`.
    temp19-weightunit = `KG`.
    temp19-quantity = `20`.
    temp19-price = '1199.00'.
    temp19-currencycode = `EUR`.
    INSERT temp19 INTO TABLE temp18.
    temp19-name = `ITelO FlexTop I9800`.
    temp19-productid = `HT-8003`.
    temp19-category = `Laptops`.
    temp19-maincategory = `Computer Systems`.
    temp19-suppliername = `Titanium`.
    temp19-description = `Notebook with 2,80 GHz quad core, 8 GB DDR3 SDRAM, 1000 GB Hard Disc, Windows 8`.
    temp19-width = `48`.
    temp19-depth = `31`.
    temp19-height = `4.5`.
    temp19-dimunit = `cm`.
    temp19-weightmeasure = `3.8`.
    temp19-weightunit = `KG`.
    temp19-quantity = `22`.
    temp19-price = '1388.00'.
    temp19-currencycode = `EUR`.
    INSERT temp19 INTO TABLE temp18.
    temp19-name = `Smartphone Leather Case`.
    temp19-productid = `HT-9991`.
    temp19-category = `Accessories`.
    temp19-maincategory = `Smartphones & Tablets`.
    temp19-suppliername = `Ultrasonic United`.
    temp19-description = `Button Clasp, Quality Material, 100% Leather, compatible with many smartphone models`.
    temp19-width = `48`.
    temp19-depth = `31`.
    temp19-height = `4.5`.
    temp19-dimunit = `cm`.
    temp19-weightmeasure = `0.02`.
    temp19-weightunit = `KG`.
    temp19-quantity = `12`.
    temp19-price = '25.00'.
    temp19-currencycode = `EUR`.
    INSERT temp19 INTO TABLE temp18.
    temp19-name = `Smartphone Alpha`.
    temp19-productid = `HT-9992`.
    temp19-category = `Smartphones and Tablets`.
    temp19-maincategory = `Smartphones & Tablets`.
    temp19-suppliername = `Ultrasonic United`.
    temp19-description = `7 inch 1280x800 HD display (216 ppi), Quad-core processor, 16 GB internal storage (actual formatted capacity will be less), 4325 mAh battery (Up to 8 hours of active use), white or black`.
    temp19-width = `48`.
    temp19-depth = `31`.
    temp19-height = `4.5`.
    temp19-dimunit = `cm`.
    temp19-weightmeasure = `0.75`.
    temp19-weightunit = `KG`.
    temp19-quantity = `13`.
    temp19-price = '599.00'.
    temp19-currencycode = `EUR`.
    INSERT temp19 INTO TABLE temp18.
    temp19-name = `Mini Tablet`.
    temp19-productid = `HT-9993`.
    temp19-category = `Smartphones and Tablets`.
    temp19-maincategory = `Smartphones & Tablets`.
    temp19-suppliername = `Ultrasonic United`.
    temp19-description = `7 inch 1280x800 HD display (216 ppi), Quad-core processor, 16 GB internal storage, 4325 mAh battery (Up to 8 hours of active use)`.
    temp19-width = `48`.
    temp19-depth = `31`.
    temp19-height = `4.5`.
    temp19-dimunit = `cm`.
    temp19-weightmeasure = `3.8`.
    temp19-weightunit = `KG`.
    temp19-quantity = `10`.
    temp19-price = '833.00'.
    temp19-currencycode = `EUR`.
    INSERT temp19 INTO TABLE temp18.
    temp19-name = `Camcorder View`.
    temp19-productid = `HT-9994`.
    temp19-category = `Accessories`.
    temp19-maincategory = `TV, Video & HiFi`.
    temp19-suppliername = `Ultrasonic United`.
    temp19-description = `1920x1080 Full HD, image stabilization reduces blur, 27x Optical / 32x Extended Zoom, wide angle Lens, 2.7" wide LCD display`.
    temp19-width = `48`.
    temp19-depth = `31`.
    temp19-height = `27`.
    temp19-dimunit = `cm`.
    temp19-weightmeasure = `3.8`.
    temp19-weightunit = `KG`.
    temp19-quantity = `50`.
    temp19-price = '1388.00'.
    temp19-currencycode = `EUR`.
    INSERT temp19 INTO TABLE temp18.
    temp19-name = `Tablet Pouch`.
    temp19-productid = `HT-9995`.
    temp19-category = `Accessories`.
    temp19-maincategory = `Smartphones & Tablets`.
    temp19-suppliername = `Titanium`.
    temp19-description = `Stylish tablet pouch, protects from scratches, color: black`.
    temp19-width = `25`.
    temp19-depth = `40`.
    temp19-height = `4.5`.
    temp19-dimunit = `cm`.
    temp19-weightmeasure = `0.03`.
    temp19-weightunit = `KG`.
    temp19-quantity = `34`.
    temp19-price = '20.00'.
    temp19-currencycode = `EUR`.
    INSERT temp19 INTO TABLE temp18.
    temp19-name = `Tablet Pouch`.
    temp19-productid = `HT-9996`.
    temp19-category = `Accessories`.
    temp19-maincategory = `Smartphones & Tablets`.
    temp19-suppliername = `Titanium`.
    temp19-description = `Stylish tablet pouch, protects from scratches, color: black`.
    temp19-width = `25`.
    temp19-depth = `40`.
    temp19-height = `4.5`.
    temp19-dimunit = `cm`.
    temp19-weightmeasure = `0.03`.
    temp19-weightunit = `KG`.
    temp19-quantity = `34`.
    temp19-price = '20.00'.
    temp19-currencycode = `EUR`.
    INSERT temp19 INTO TABLE temp18.
    temp19-name = `e-Book Reader ReadMe`.
    temp19-productid = `HT-9997`.
    temp19-category = `Smartphones and Tablets`.
    temp19-maincategory = `Smartphones & Tablets`.
    temp19-suppliername = `Titanium`.
    temp19-description = `6-Inch E Ink Screen, Access To e-book Store, Adjustable Font Styles and Sizes, Stores Up To 1,000 Books`.
    temp19-width = `48`.
    temp19-depth = `31`.
    temp19-height = `4.5`.
    temp19-dimunit = `cm`.
    temp19-weightmeasure = `3.8`.
    temp19-weightunit = `KG`.
    temp19-quantity = `23`.
    temp19-price = '33.00'.
    temp19-currencycode = `EUR`.
    INSERT temp19 INTO TABLE temp18.
    temp19-name = `Smartphone Beta`.
    temp19-productid = `HT-9998`.
    temp19-category = `Smartphones and Tablets`.
    temp19-maincategory = `Smartphones & Tablets`.
    temp19-suppliername = `Titanium`.
    temp19-description = `5 Megapixel Camera, Wi-Fi 802.11 b/g/n, Bluetooth, GPS Available-GPS support`.
    temp19-width = `48`.
    temp19-depth = `31`.
    temp19-height = `4.5`.
    temp19-dimunit = `cm`.
    temp19-weightmeasure = `0.75`.
    temp19-weightunit = `KG`.
    temp19-quantity = `21`.
    temp19-price = '30.00'.
    temp19-currencycode = `EUR`.
    INSERT temp19 INTO TABLE temp18.
    temp19-name = `Maxi Tablet`.
    temp19-productid = `HT-9999`.
    temp19-category = `Tablets`.
    temp19-maincategory = `Smartphones & Tablets`.
    temp19-suppliername = `Titanium`.
    temp19-description = `10.1-inch Multitouch HD Screen (1280 x 800), 16GB Internal Memory, Wireless N Wi-Fi; Bluetooth, GPS Enabled, 1GHz Dual-Core Processor`.
    temp19-width = `48`.
    temp19-depth = `31`.
    temp19-height = `4.5`.
    temp19-dimunit = `cm`.
    temp19-weightmeasure = `3.8`.
    temp19-weightunit = `KG`.
    temp19-quantity = `20`.
    temp19-price = '749.00'.
    temp19-currencycode = `EUR`.
    INSERT temp19 INTO TABLE temp18.
    temp19-name = `Flyer`.
    temp19-productid = `PF-1000`.
    temp19-category = `Accessories`.
    temp19-maincategory = `Computer Systems`.
    temp19-suppliername = `Titanium`.
    temp19-description = `Flyer for our product palette`.
    temp19-width = `46`.
    temp19-depth = `30`.
    temp19-height = `3`.
    temp19-dimunit = `cm`.
    temp19-weightmeasure = `0.01`.
    temp19-weightunit = `KG`.
    temp19-quantity = `33`.
    temp19-price = '0.00'.
    temp19-currencycode = `EUR`.
    INSERT temp19 INTO TABLE temp18.
    t_products = temp18.

    " weightState per the demo Formatter (parseFloat thresholds), computed in ABAP
    " (thin frontend): all product weights are < 1000, so Success throughout
    LOOP AT t_products REFERENCE INTO product.
      temp21 = product->weightmeasure.
      weight_num = temp21.
      IF weight_num < 0.
        temp22 = `None`.
      ELSEIF weight_num < 1000.
        temp22 = `Success`.
      ELSEIF weight_num < 2000.
        temp22 = `Warning`.
      ELSE.
        temp22 = `Error`.
      ENDIF.
      product->weight_state = temp22.
    ENDLOOP.

  ENDMETHOD.

ENDCLASS.
