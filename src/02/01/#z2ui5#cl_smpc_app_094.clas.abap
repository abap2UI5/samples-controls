" @keywords popover sap.m controlling click behavior html app table toolbar title column text
" @summary In some cases the closing behavior of the Popover can lead to drill down navigation. This sample demonstrates how you can control this.
" @origin sap.m.sample.PopoverControllingCloseBehavior - https://sdk.openui5.org/entity/sap.m.Popover/sample/sap.m.sample.PopoverControllingCloseBehavior (evidence: live 2026-11-15 - part of a collective run; code changed since)
CLASS /z2ui5/cl_smpc_app_094 DEFINITION PUBLIC.

  PUBLIC SECTION.
    INTERFACES /z2ui5/if_app.

    TYPES:
      BEGIN OF ty_s_product,
        name          TYPE string,
        productid     TYPE string,
        quantity      TYPE string,
        uom           TYPE string,
        weightmeasure TYPE string,
        weightunit    TYPE string,
        price         TYPE p LENGTH 8 DECIMALS 2,
        currencycode  TYPE string,
        productpicurl TYPE string,
      END OF ty_s_product.
    DATA t_products TYPE STANDARD TABLE OF ty_s_product WITH DEFAULT KEY.

  PROTECTED SECTION.
    DATA client TYPE REF TO /z2ui5/if_client.

    METHODS view_display.
    METHODS on_event.
    METHODS model_init.

  PRIVATE SECTION.
ENDCLASS.


CLASS /z2ui5/cl_smpc_app_094 IMPLEMENTATION.

  METHOD /z2ui5/if_app~main.
      DATA temp1 TYPE string_table.

    me->client = client.
    IF client->check_on_init( ) IS NOT INITIAL.
      model_init( ).
      " onInit: oModel.setSizeLimit( 10 ) - the model-level limit 1:1, so the
      " table renders the ten rows the original shows, not all 123
      CLEAR temp1.
      INSERT `10` INTO TABLE temp1.
      INSERT client->cs_view-main INTO TABLE temp1.
      client->follow_up_action( val   = client->cs_event-set_size_limit
                                t_arg = temp1 ).
      view_display( ).
    ELSEIF client->check_on_navigated( ) IS NOT INITIAL.
      view_display( ).
    ELSEIF client->check_on_event( ) IS NOT INITIAL.
      on_event( ).
    ENDIF.

  ENDMETHOD.


  METHOD view_display.

    DATA view TYPE REF TO /z2ui5/cl_ui5_view_builder.
    DATA temp3 TYPE string_table.
    view = /z2ui5/cl_ui5_view_builder=>factory( ).

    CLEAR temp3.
    INSERT `$event.getSource().getBindingContext().getPath().split('/').pop()` INTO TABLE temp3.
    INSERT `$event.getSource().getId()` INTO TABLE temp3.
    view->ele( n = `View` ns = `mvc`
        )->a( n = `xmlns:mvc`  v = `sap.ui.core.mvc`
        )->a( n = `xmlns`      v = `sap.m`
        )->a( n = `xmlns:core` v = `sap.ui.core`

        " the rule behind disablePointerEvents/enablePointerEvents. The css
        " control method cannot carry it - pointer-events is not on the
        " framework's CSS_PROPERTIES whitelist - so the popover toggles a
        " style CLASS instead, which is. \{ \} escaped: the XMLView parser
        " reads an unescaped brace as a binding
        )->tag( n = `HTML` ns = `core`
            )->a( n = `content` v = `<style>.tableNoPointerEvents\{pointer-events:none\}</style>`

        )->ele( `App`
            )->ele( `pages`
                )->ele( `Page`
                    )->a( n = `class` v = `sapUiContentPadding`
                    )->a( n = `title` v = `Header`
                    )->ele( `content`
                        )->ele( `Table`
                            )->a( n = `id`        v = `idProductsTable`
                            )->a( n = `mode`      v = `MultiSelect`
                            )->a( n = `inset`     v = `false`
                            )->a( n = `items`     v = |\{ path: '{ client->_bind_path( t_products ) }', sorter: \{ path: 'NAME' \} \}|
                            )->a( n = `itemPress` v = client->_event( `DRILL` )

                            )->ele( `headerToolbar`
                                )->ele( `Toolbar`
                                    )->tag( `Title`
                                        )->a( n = `text`  v = `Table - click events are disabled while a popover is open`
                                        )->a( n = `level` v = `H2`

                                )->end(
                            )->end(

                            )->ele( `columns`
                                )->ele( `Column`
                                    )->tag( `Text`
                                        )->a( n = `text` v = `Product`

                                )->end(
                                )->ele( `Column`
                                    )->tag( `Text`
                                        )->a( n = `text` v = `ID (Example feature)`

                                )->end(
                                )->ele( `Column`
                                    )->a( n = `hAlign`         v = `End`
                                    )->a( n = `width`          v = `12em`
                                    )->a( n = `minScreenWidth` v = `Tablet`
                                    )->a( n = `demandPopin`    v = `true`
                                    )->tag( `Text`
                                        )->a( n = `text` v = `Quantity`

                                )->end(
                                )->ele( `Column`
                                    )->a( n = `minScreenWidth` v = `Tablet`
                                    )->a( n = `demandPopin`    v = `true`
                                    )->a( n = `hAlign`         v = `End`
                                    )->tag( `Text`
                                        )->a( n = `text` v = `Weight`

                                )->end(
                                )->ele( `Column`
                                    )->a( n = `hAlign` v = `End`
                                    )->tag( `Text`
                                        )->a( n = `text` v = `Unit Price`

                                )->end(
                            )->end(

                            )->ele( `items`
                                )->ele( `ColumnListItem`
                                    )->a( n = `vAlign` v = `Middle`
                                    )->a( n = `type`   v = `Navigation`
                                    )->ele( `cells`
                                        )->tag( `ObjectIdentifier`
                                            )->a( n = `title` v = `{NAME}`
                                        )->tag( `Link`
                                            )->a( n = `text`         v = `{PRODUCTID}`
                                            )->a( n = `press`        v = client->_event( val   = `POPOVER`
                                                                                         t_arg = temp3 )
                                            )->a( n = `ariaHasPopup` v = `Dialog`
                                        )->tag( `Input`
                                            )->a( n = `value`       v = `{QUANTITY}`
                                            " the ORIGINAL writes type="{Text}"
                                            " (PopoverControllingCloseBehavior.view.xml): it meant the literal
                                            " enum value and wrote a binding, so the property falls back to
                                            " its default. Ported verbatim rather than repaired
                                            " abap2ui5lint-disable-next-line unknown-binding-path -- the sample's own quirk
                                            )->a( n = `type`        v = `{Text}`
                                            )->a( n = `description` v = `{UOM}`
                                            )->a( n = `fieldWidth`  v = `{60%}`
                                        )->tag( `ObjectNumber`
                                            )->a( n = `number` v = `{WEIGHTMEASURE}`
                                            )->a( n = `unit`   v = `{WEIGHTUNIT}`
                                        )->tag( `ObjectNumber`
                                            )->a( n = `number` v = |\{ parts:[\{path:'PRICE'\},\{path:'CURRENCYCODE'\}], type: 'sap.ui.model.type.Currency', formatOptions: \{showMeasure: false\} \}|
                                            )->a( n = `unit`   v = `{CURRENCYCODE}`

                                    )->end(
                                )->end(
                            )->end(
                        )->end(
                    )->end(
                )->end(
            )->end(
        )->end( ).

    client->view_display( view->stringify( ) ).

  ENDMETHOD.


  METHOD on_event.
        DATA idx TYPE string.
        DATA popup TYPE REF TO /z2ui5/cl_ui5_view_builder.
        DATA temp5 TYPE string_table.
        DATA temp1 TYPE string_table.
        DATA temp7 TYPE string_table.

    CASE client->get_event( ).
      WHEN `DRILL`.
        client->message_toast_display( `Drill down activated.` ).
      WHEN `ACTION`.
        " the popover's Action button: toast + close (1:1 with the original
        " handleActionPress - MessageToast.show + myPopover.close())
        client->message_toast_display( `Action has been pressed` ).
        client->follow_up_action( client->cs_event-popover_close ).
      WHEN `POPOVER`.
        " the original opens a Popover bound to the pressed row (title=ProductId,
        " Name + Image). Instead of copying each field into an event arg, the
        " popover uses relative bindings and follow_up_action element-binds the
        " popover slot to t_products/<index>; the row index and the Link's control
        " id arrive as the two event args.
        idx = client->get_event_arg( ).
        popup = /z2ui5/cl_ui5_view_builder=>factory( ).
        CLEAR temp5.
        INSERT `idProductsTable` INTO TABLE temp5.
        INSERT `addStyleClass` INTO TABLE temp5.
        INSERT `tableNoPointerEvents` INTO TABLE temp5.
        CLEAR temp1.
        INSERT `idProductsTable` INTO TABLE temp1.
        INSERT `removeStyleClass` INTO TABLE temp1.
        INSERT `tableNoPointerEvents` INTO TABLE temp1.
        popup->ele( n = `FragmentDefinition` ns = `core`
            )->a( n = `xmlns`      v = `sap.m`
            )->a( n = `xmlns:core` v = `sap.ui.core`
            )->ele( `Popover`
                )->a( n = `id`           v = `myPopover`
                )->a( n = `title`        v = `{PRODUCTID}`
                )->a( n = `class`        v = `sapUiContentPadding`
                )->a( n = `placement`    v = `Right`
                )->a( n = `initialFocus` v = `action`
                " attachAfterOpen -> disablePointerEvents, afterClose -> enable:
                " clicks on the table are dead while the popover is open, which
                " is the behaviour the page header advertises
                )->a( n = `afterOpen`    v = client->follow_up_action(
                                                val   = client->cs_event-control_by_id
                                                t_arg = temp5 )
                )->a( n = `afterClose`   v = client->follow_up_action(
                                                val   = client->cs_event-control_by_id
                                                t_arg = temp1 )
                )->ele( `footer`
                    )->ele( `Toolbar`
                        )->tag( `ToolbarSpacer`
                        )->tag( `Button`
                            )->a( n = `id`    v = `action`
                            )->a( n = `text`  v = `Action`
                            )->a( n = `press` v = client->_event( `ACTION` )

                    )->end(
                )->end(
                )->ele( `VBox`
                    )->tag( `Title`
                        )->a( n = `text` v = `{NAME}`
                    )->tag( `Image`
                        )->a( n = `src`          v = `{PRODUCTPICURL}`
                        )->a( n = `width`        v = `15em`
                        )->a( n = `densityAware` v = `false`

                )->end(
            )->end( ).
        client->popover_display( xml   = popup->stringify( )
                                 by_id = client->get_event_arg( 2 ) ).
        CLEAR temp7.
        INSERT idx INTO TABLE temp7.
        INSERT client->_bind( t_products ) INTO TABLE temp7.
        client->follow_up_action( val   = client->cs_event-bind_element
                                  view  = client->cs_view-popover
                                  t_arg = temp7 ).
    ENDCASE.

  ENDMETHOD.


  METHOD model_init.

    " full mock /ProductCollection (sap/ui/demo/mock/products.json), verbatim
    DATA temp9 LIKE t_products.
    DATA temp10 LIKE LINE OF temp9.
    DATA temp11 LIKE t_products.
    DATA temp12 LIKE LINE OF temp11.
    CLEAR temp9.
    temp10-name = `Notebook Basic 15`.
    temp10-productid = `HT-1000`.
    temp10-quantity = `10`.
    temp10-uom = `PC`.
    temp10-weightmeasure = `4.2`.
    temp10-weightunit = `KG`.
    temp10-price = '956.00'.
    temp10-currencycode = `EUR`.
    temp10-productpicurl = `https://sdk.openui5.org/test-resources/sap/ui/documentation/sdk/images/HT-1000.jpg`.
    INSERT temp10 INTO TABLE temp9.
    temp10-name = `Notebook Basic 17`.
    temp10-productid = `HT-1001`.
    temp10-quantity = `20`.
    temp10-uom = `PC`.
    temp10-weightmeasure = `4.5`.
    temp10-weightunit = `KG`.
    temp10-price = '1249.00'.
    temp10-currencycode = `EUR`.
    temp10-productpicurl = `https://sdk.openui5.org/test-resources/sap/ui/documentation/sdk/images/HT-1001.jpg`.
    INSERT temp10 INTO TABLE temp9.
    temp10-name = `Notebook Basic 18`.
    temp10-productid = `HT-1002`.
    temp10-quantity = `10`.
    temp10-uom = `PC`.
    temp10-weightmeasure = `4.2`.
    temp10-weightunit = `KG`.
    temp10-price = '1570.00'.
    temp10-currencycode = `EUR`.
    temp10-productpicurl = `https://sdk.openui5.org/test-resources/sap/ui/documentation/sdk/images/HT-1002.jpg`.
    INSERT temp10 INTO TABLE temp9.
    temp10-name = `Notebook Basic 19`.
    temp10-productid = `HT-1003`.
    temp10-quantity = `15`.
    temp10-uom = `PC`.
    temp10-weightmeasure = `4.2`.
    temp10-weightunit = `KG`.
    temp10-price = '1650.00'.
    temp10-currencycode = `EUR`.
    temp10-productpicurl = `https://sdk.openui5.org/test-resources/sap/ui/documentation/sdk/images/HT-1003.jpg`.
    INSERT temp10 INTO TABLE temp9.
    temp10-name = `ITelO Vault`.
    temp10-productid = `HT-1007`.
    temp10-quantity = `15`.
    temp10-uom = `PC`.
    temp10-weightmeasure = `0.2`.
    temp10-weightunit = `KG`.
    temp10-price = '299.00'.
    temp10-currencycode = `EUR`.
    temp10-productpicurl = `https://sdk.openui5.org/test-resources/sap/ui/documentation/sdk/images/HT-1007.jpg`.
    INSERT temp10 INTO TABLE temp9.
    temp10-name = `Notebook Professional 15`.
    temp10-productid = `HT-1010`.
    temp10-quantity = `16`.
    temp10-uom = `PC`.
    temp10-weightmeasure = `4.3`.
    temp10-weightunit = `KG`.
    temp10-price = '1999.00'.
    temp10-currencycode = `EUR`.
    temp10-productpicurl = `https://sdk.openui5.org/test-resources/sap/ui/documentation/sdk/images/HT-1010.jpg`.
    INSERT temp10 INTO TABLE temp9.
    temp10-name = `Notebook Professional 17`.
    temp10-productid = `HT-1011`.
    temp10-quantity = `17`.
    temp10-uom = `PC`.
    temp10-weightmeasure = `4.1`.
    temp10-weightunit = `KG`.
    temp10-price = '2299.00'.
    temp10-currencycode = `EUR`.
    temp10-productpicurl = `https://sdk.openui5.org/test-resources/sap/ui/documentation/sdk/images/HT-1011.jpg`.
    INSERT temp10 INTO TABLE temp9.
    temp10-name = `ITelO Vault Net`.
    temp10-productid = `HT-1020`.
    temp10-quantity = `14`.
    temp10-uom = `PC`.
    temp10-weightmeasure = `0.16`.
    temp10-weightunit = `KG`.
    temp10-price = '459.00'.
    temp10-currencycode = `EUR`.
    temp10-productpicurl = `https://sdk.openui5.org/test-resources/sap/ui/documentation/sdk/images/HT-1020.jpg`.
    INSERT temp10 INTO TABLE temp9.
    temp10-name = `ITelO Vault SAT`.
    temp10-productid = `HT-1021`.
    temp10-quantity = `50`.
    temp10-uom = `PC`.
    temp10-weightmeasure = `0.18`.
    temp10-weightunit = `KG`.
    temp10-price = '149.00'.
    temp10-currencycode = `EUR`.
    temp10-productpicurl = `https://sdk.openui5.org/test-resources/sap/ui/documentation/sdk/images/HT-1021.jpg`.
    INSERT temp10 INTO TABLE temp9.
    temp10-name = `Comfort Easy`.
    temp10-productid = `HT-1022`.
    temp10-quantity = `30`.
    temp10-uom = `PC`.
    temp10-weightmeasure = `0.2`.
    temp10-weightunit = `KG`.
    temp10-price = '1679.00'.
    temp10-currencycode = `EUR`.
    temp10-productpicurl = `https://sdk.openui5.org/test-resources/sap/ui/documentation/sdk/images/HT-1022.jpg`.
    INSERT temp10 INTO TABLE temp9.
    temp10-name = `Comfort Senior`.
    temp10-productid = `HT-1023`.
    temp10-quantity = `24`.
    temp10-uom = `PC`.
    temp10-weightmeasure = `0.8`.
    temp10-weightunit = `KG`.
    temp10-price = '512.00'.
    temp10-currencycode = `EUR`.
    temp10-productpicurl = `https://sdk.openui5.org/test-resources/sap/ui/documentation/sdk/images/HT-1023.jpg`.
    INSERT temp10 INTO TABLE temp9.
    temp10-name = `Ergo Screen E-I`.
    temp10-productid = `HT-1030`.
    temp10-quantity = `14`.
    temp10-uom = `PC`.
    temp10-weightmeasure = `21`.
    temp10-weightunit = `KG`.
    temp10-price = '230.00'.
    temp10-currencycode = `EUR`.
    temp10-productpicurl = `https://sdk.openui5.org/test-resources/sap/ui/documentation/sdk/images/HT-1030.jpg`.
    INSERT temp10 INTO TABLE temp9.
    temp10-name = `Ergo Screen E-II`.
    temp10-productid = `HT-1031`.
    temp10-quantity = `24`.
    temp10-uom = `PC`.
    temp10-weightmeasure = `21`.
    temp10-weightunit = `KG`.
    temp10-price = '285.00'.
    temp10-currencycode = `EUR`.
    temp10-productpicurl = `https://sdk.openui5.org/test-resources/sap/ui/documentation/sdk/images/HT-1031.jpg`.
    INSERT temp10 INTO TABLE temp9.
    temp10-name = `Ergo Screen E-III`.
    temp10-productid = `HT-1032`.
    temp10-quantity = `50`.
    temp10-uom = `PC`.
    temp10-weightmeasure = `21`.
    temp10-weightunit = `KG`.
    temp10-price = '345.00'.
    temp10-currencycode = `EUR`.
    temp10-productpicurl = `https://sdk.openui5.org/test-resources/sap/ui/documentation/sdk/images/HT-1032.jpg`.
    INSERT temp10 INTO TABLE temp9.
    temp10-name = `Flat Basic`.
    temp10-productid = `HT-1035`.
    temp10-quantity = `23`.
    temp10-uom = `PC`.
    temp10-weightmeasure = `14`.
    temp10-weightunit = `KG`.
    temp10-price = '399.00'.
    temp10-currencycode = `EUR`.
    temp10-productpicurl = `https://sdk.openui5.org/test-resources/sap/ui/documentation/sdk/images/HT-1035.jpg`.
    INSERT temp10 INTO TABLE temp9.
    temp10-name = `Flat Future`.
    temp10-productid = `HT-1036`.
    temp10-quantity = `22`.
    temp10-uom = `PC`.
    temp10-weightmeasure = `15`.
    temp10-weightunit = `KG`.
    temp10-price = '430.00'.
    temp10-currencycode = `EUR`.
    temp10-productpicurl = `https://sdk.openui5.org/test-resources/sap/ui/documentation/sdk/images/HT-1036.jpg`.
    INSERT temp10 INTO TABLE temp9.
    temp10-name = `Flat XL`.
    temp10-productid = `HT-1037`.
    temp10-quantity = `23`.
    temp10-uom = `PC`.
    temp10-weightmeasure = `17`.
    temp10-weightunit = `KG`.
    temp10-price = '1230.00'.
    temp10-currencycode = `EUR`.
    temp10-productpicurl = `https://sdk.openui5.org/test-resources/sap/ui/documentation/sdk/images/HT-1037.jpg`.
    INSERT temp10 INTO TABLE temp9.
    temp10-name = `Laser Professional Eco`.
    temp10-productid = `HT-1040`.
    temp10-quantity = `21`.
    temp10-uom = `PC`.
    temp10-weightmeasure = `32`.
    temp10-weightunit = `KG`.
    temp10-price = '830.00'.
    temp10-currencycode = `EUR`.
    temp10-productpicurl = `https://sdk.openui5.org/test-resources/sap/ui/documentation/sdk/images/HT-1040.jpg`.
    INSERT temp10 INTO TABLE temp9.
    temp10-name = `Laser Basic`.
    temp10-productid = `HT-1041`.
    temp10-quantity = `8`.
    temp10-uom = `PC`.
    temp10-weightmeasure = `23`.
    temp10-weightunit = `KG`.
    temp10-price = '490.00'.
    temp10-currencycode = `EUR`.
    temp10-productpicurl = `https://sdk.openui5.org/test-resources/sap/ui/documentation/sdk/images/HT-1041.jpg`.
    INSERT temp10 INTO TABLE temp9.
    temp10-name = `Laser Allround`.
    temp10-productid = `HT-1042`.
    temp10-quantity = `9`.
    temp10-uom = `PC`.
    temp10-weightmeasure = `17`.
    temp10-weightunit = `KG`.
    temp10-price = '349.00'.
    temp10-currencycode = `EUR`.
    temp10-productpicurl = `https://sdk.openui5.org/test-resources/sap/ui/documentation/sdk/images/HT-1042.jpg`.
    INSERT temp10 INTO TABLE temp9.
    temp10-name = `Ultra Jet Super Color`.
    temp10-productid = `HT-1050`.
    temp10-quantity = `17`.
    temp10-uom = `PC`.
    temp10-weightmeasure = `3`.
    temp10-weightunit = `KG`.
    temp10-price = '139.00'.
    temp10-currencycode = `EUR`.
    temp10-productpicurl = `https://sdk.openui5.org/test-resources/sap/ui/documentation/sdk/images/HT-1050.jpg`.
    INSERT temp10 INTO TABLE temp9.
    temp10-name = `Ultra Jet Mobile`.
    temp10-productid = `HT-1051`.
    temp10-quantity = `18`.
    temp10-uom = `PC`.
    temp10-weightmeasure = `1.9`.
    temp10-weightunit = `KG`.
    temp10-price = '99.00'.
    temp10-currencycode = `EUR`.
    temp10-productpicurl = `https://sdk.openui5.org/test-resources/sap/ui/documentation/sdk/images/HT-1051.jpg`.
    INSERT temp10 INTO TABLE temp9.
    temp10-name = `Ultra Jet Super Highspeed`.
    temp10-productid = `HT-1052`.
    temp10-quantity = `25`.
    temp10-uom = `PC`.
    temp10-weightmeasure = `18`.
    temp10-weightunit = `KG`.
    temp10-price = '170.00'.
    temp10-currencycode = `EUR`.
    temp10-productpicurl = `https://sdk.openui5.org/test-resources/sap/ui/documentation/sdk/images/HT-1052.jpg`.
    INSERT temp10 INTO TABLE temp9.
    temp10-name = `Multi Print`.
    temp10-productid = `HT-1055`.
    temp10-quantity = `16`.
    temp10-uom = `PC`.
    temp10-weightmeasure = `6.3`.
    temp10-weightunit = `KG`.
    temp10-price = '99.00'.
    temp10-currencycode = `EUR`.
    temp10-productpicurl = `https://sdk.openui5.org/test-resources/sap/ui/documentation/sdk/images/HT-1055.jpg`.
    INSERT temp10 INTO TABLE temp9.
    temp10-name = `Multi Color`.
    temp10-productid = `HT-1056`.
    temp10-quantity = `5`.
    temp10-uom = `PC`.
    temp10-weightmeasure = `4.3`.
    temp10-weightunit = `KG`.
    temp10-price = '119.00'.
    temp10-currencycode = `EUR`.
    temp10-productpicurl = `https://sdk.openui5.org/test-resources/sap/ui/documentation/sdk/images/HT-1056.jpg`.
    INSERT temp10 INTO TABLE temp9.
    temp10-name = `Cordless Mouse`.
    temp10-productid = `HT-1060`.
    temp10-quantity = `25`.
    temp10-uom = `PC`.
    temp10-weightmeasure = `0.09`.
    temp10-weightunit = `KG`.
    temp10-price = '9.00'.
    temp10-currencycode = `EUR`.
    temp10-productpicurl = `https://sdk.openui5.org/test-resources/sap/ui/documentation/sdk/images/HT-1060.jpg`.
    INSERT temp10 INTO TABLE temp9.
    temp10-name = `Speed Mouse`.
    temp10-productid = `HT-1061`.
    temp10-quantity = `12`.
    temp10-uom = `PC`.
    temp10-weightmeasure = `0.09`.
    temp10-weightunit = `KG`.
    temp10-price = '7.00'.
    temp10-currencycode = `EUR`.
    temp10-productpicurl = `https://sdk.openui5.org/test-resources/sap/ui/documentation/sdk/images/HT-1061.jpg`.
    INSERT temp10 INTO TABLE temp9.
    temp10-name = `Track Mouse`.
    temp10-productid = `HT-1062`.
    temp10-quantity = `12`.
    temp10-uom = `PC`.
    temp10-weightmeasure = `0.03`.
    temp10-weightunit = `KG`.
    temp10-price = '11.00'.
    temp10-currencycode = `EUR`.
    temp10-productpicurl = `https://sdk.openui5.org/test-resources/sap/ui/documentation/sdk/images/HT-1062.jpg`.
    INSERT temp10 INTO TABLE temp9.
    temp10-name = `Ergonomic Keyboard`.
    temp10-productid = `HT-1063`.
    temp10-quantity = `50`.
    temp10-uom = `PC`.
    temp10-weightmeasure = `2.1`.
    temp10-weightunit = `KG`.
    temp10-price = '14.00'.
    temp10-currencycode = `EUR`.
    temp10-productpicurl = `https://sdk.openui5.org/test-resources/sap/ui/documentation/sdk/images/HT-1063.jpg`.
    INSERT temp10 INTO TABLE temp9.
    temp10-name = `Internet Keyboard`.
    temp10-productid = `HT-1064`.
    temp10-quantity = `35`.
    temp10-uom = `PC`.
    temp10-weightmeasure = `1.8`.
    temp10-weightunit = `KG`.
    temp10-price = '16.00'.
    temp10-currencycode = `EUR`.
    temp10-productpicurl = `https://sdk.openui5.org/test-resources/sap/ui/documentation/sdk/images/HT-1064.jpg`.
    INSERT temp10 INTO TABLE temp9.
    temp10-name = `Media Keyboard`.
    temp10-productid = `HT-1065`.
    temp10-quantity = `26`.
    temp10-uom = `PC`.
    temp10-weightmeasure = `2.3`.
    temp10-weightunit = `KG`.
    temp10-price = '26.00'.
    temp10-currencycode = `EUR`.
    temp10-productpicurl = `https://sdk.openui5.org/test-resources/sap/ui/documentation/sdk/images/HT-1065.jpg`.
    INSERT temp10 INTO TABLE temp9.
    temp10-name = `Mousepad`.
    temp10-productid = `HT-1066`.
    temp10-quantity = `12`.
    temp10-uom = `PC`.
    temp10-weightmeasure = `80`.
    temp10-weightunit = `G`.
    temp10-price = '6.99'.
    temp10-currencycode = `EUR`.
    temp10-productpicurl = `https://sdk.openui5.org/test-resources/sap/ui/documentation/sdk/images/HT-1066.jpg`.
    INSERT temp10 INTO TABLE temp9.
    temp10-name = `Ergo Mousepad`.
    temp10-productid = `HT-1067`.
    temp10-quantity = `16`.
    temp10-uom = `PC`.
    temp10-weightmeasure = `80`.
    temp10-weightunit = `G`.
    temp10-price = '8.99'.
    temp10-currencycode = `EUR`.
    temp10-productpicurl = `https://sdk.openui5.org/test-resources/sap/ui/documentation/sdk/images/HT-1067.jpg`.
    INSERT temp10 INTO TABLE temp9.
    temp10-name = `Designer Mousepad`.
    temp10-productid = `HT-1068`.
    temp10-quantity = `26`.
    temp10-uom = `PC`.
    temp10-weightmeasure = `90`.
    temp10-weightunit = `G`.
    temp10-price = '12.99'.
    temp10-currencycode = `EUR`.
    temp10-productpicurl = `https://sdk.openui5.org/test-resources/sap/ui/documentation/sdk/images/HT-1068.jpg`.
    INSERT temp10 INTO TABLE temp9.
    temp10-name = `Universal card reader`.
    temp10-productid = `HT-1069`.
    temp10-quantity = `22`.
    temp10-uom = `PC`.
    temp10-weightmeasure = `45`.
    temp10-weightunit = `G`.
    temp10-price = '14.00'.
    temp10-currencycode = `EUR`.
    temp10-productpicurl = `https://sdk.openui5.org/test-resources/sap/ui/documentation/sdk/images/HT-1069.jpg`.
    INSERT temp10 INTO TABLE temp9.
    temp10-name = `Proctra X`.
    temp10-productid = `HT-1070`.
    temp10-quantity = `15`.
    temp10-uom = `PC`.
    temp10-weightmeasure = `0.255`.
    temp10-weightunit = `KG`.
    temp10-price = '70.90'.
    temp10-currencycode = `EUR`.
    temp10-productpicurl = `https://sdk.openui5.org/test-resources/sap/ui/documentation/sdk/images/HT-1070.jpg`.
    INSERT temp10 INTO TABLE temp9.
    temp10-name = `Gladiator MX`.
    temp10-productid = `HT-1071`.
    temp10-quantity = `16`.
    temp10-uom = `PC`.
    temp10-weightmeasure = `0.3`.
    temp10-weightunit = `KG`.
    temp10-price = '81.70'.
    temp10-currencycode = `EUR`.
    temp10-productpicurl = `https://sdk.openui5.org/test-resources/sap/ui/documentation/sdk/images/HT-1071.jpg`.
    INSERT temp10 INTO TABLE temp9.
    temp10-name = `Hurricane GX`.
    temp10-productid = `HT-1072`.
    temp10-quantity = `13`.
    temp10-uom = `PC`.
    temp10-weightmeasure = `0.4`.
    temp10-weightunit = `KG`.
    temp10-price = '101.20'.
    temp10-currencycode = `EUR`.
    temp10-productpicurl = `https://sdk.openui5.org/test-resources/sap/ui/documentation/sdk/images/HT-1072.jpg`.
    INSERT temp10 INTO TABLE temp9.
    temp10-name = `Hurricane GX/LN`.
    temp10-productid = `HT-1073`.
    temp10-quantity = `5`.
    temp10-uom = `PC`.
    temp10-weightmeasure = `0.4`.
    temp10-weightunit = `KG`.
    temp10-price = '139.99'.
    temp10-currencycode = `EUR`.
    temp10-productpicurl = `https://sdk.openui5.org/test-resources/sap/ui/documentation/sdk/images/HT-1073.jpg`.
    INSERT temp10 INTO TABLE temp9.
    temp10-name = `Photo Scan`.
    temp10-productid = `HT-1080`.
    temp10-quantity = `8`.
    temp10-uom = `PC`.
    temp10-weightmeasure = `2.3`.
    temp10-weightunit = `KG`.
    temp10-price = '129.00'.
    temp10-currencycode = `EUR`.
    temp10-productpicurl = `https://sdk.openui5.org/test-resources/sap/ui/documentation/sdk/images/HT-1080.jpg`.
    INSERT temp10 INTO TABLE temp9.
    temp10-name = `Power Scan`.
    temp10-productid = `HT-1081`.
    temp10-quantity = `11`.
    temp10-uom = `PC`.
    temp10-weightmeasure = `2.4`.
    temp10-weightunit = `KG`.
    temp10-price = '89.00'.
    temp10-currencycode = `EUR`.
    temp10-productpicurl = `https://sdk.openui5.org/test-resources/sap/ui/documentation/sdk/images/HT-1081.jpg`.
    INSERT temp10 INTO TABLE temp9.
    temp10-name = `Jet Scan Professional`.
    temp10-productid = `HT-1082`.
    temp10-quantity = `13`.
    temp10-uom = `PC`.
    temp10-weightmeasure = `3.2`.
    temp10-weightunit = `KG`.
    temp10-price = '169.00'.
    temp10-currencycode = `EUR`.
    temp10-productpicurl = `https://sdk.openui5.org/test-resources/sap/ui/documentation/sdk/images/HT-1082.jpg`.
    INSERT temp10 INTO TABLE temp9.
    temp10-name = `Jet Scan Professional`.
    temp10-productid = `HT-1083`.
    temp10-quantity = `10`.
    temp10-uom = `PC`.
    temp10-weightmeasure = `3.2`.
    temp10-weightunit = `KG`.
    temp10-price = '189.00'.
    temp10-currencycode = `EUR`.
    temp10-productpicurl = `https://sdk.openui5.org/test-resources/sap/ui/documentation/sdk/images/HT-1083.jpg`.
    INSERT temp10 INTO TABLE temp9.
    temp10-name = `Copymaster`.
    temp10-productid = `HT-1085`.
    temp10-quantity = `10`.
    temp10-uom = `PC`.
    temp10-weightmeasure = `23.2`.
    temp10-weightunit = `KG`.
    temp10-price = '1499.00'.
    temp10-currencycode = `EUR`.
    temp10-productpicurl = `https://sdk.openui5.org/test-resources/sap/ui/documentation/sdk/images/HT-1085.jpg`.
    INSERT temp10 INTO TABLE temp9.
    temp10-name = `Surround Sound`.
    temp10-productid = `HT-1090`.
    temp10-quantity = `20`.
    temp10-uom = `PC`.
    temp10-weightmeasure = `3`.
    temp10-weightunit = `KG`.
    temp10-price = '39.00'.
    temp10-currencycode = `EUR`.
    temp10-productpicurl = `https://sdk.openui5.org/test-resources/sap/ui/documentation/sdk/images/HT-1090.jpg`.
    INSERT temp10 INTO TABLE temp9.
    temp10-name = `Blaster Extreme`.
    temp10-productid = `HT-1091`.
    temp10-quantity = `15`.
    temp10-uom = `PC`.
    temp10-weightmeasure = `1.4`.
    temp10-weightunit = `KG`.
    temp10-price = '26.00'.
    temp10-currencycode = `EUR`.
    temp10-productpicurl = `https://sdk.openui5.org/test-resources/sap/ui/documentation/sdk/images/HT-1091.jpg`.
    INSERT temp10 INTO TABLE temp9.
    temp10-name = `Sound Booster`.
    temp10-productid = `HT-1092`.
    temp10-quantity = `50`.
    temp10-uom = `PC`.
    temp10-weightmeasure = `2.1`.
    temp10-weightunit = `KG`.
    temp10-price = '45.00'.
    temp10-currencycode = `EUR`.
    temp10-productpicurl = `https://sdk.openui5.org/test-resources/sap/ui/documentation/sdk/images/HT-1092.jpg`.
    INSERT temp10 INTO TABLE temp9.
    temp10-name = `Lovely Sound 5.1 Wireless`.
    temp10-productid = `HT-1095`.
    temp10-quantity = `12`.
    temp10-uom = `PC`.
    temp10-weightmeasure = `80`.
    temp10-weightunit = `G`.
    temp10-price = '49.00'.
    temp10-currencycode = `EUR`.
    temp10-productpicurl = `https://sdk.openui5.org/test-resources/sap/ui/documentation/sdk/images/HT-1095.jpg`.
    INSERT temp10 INTO TABLE temp9.
    temp10-name = `Lovely Sound 5.1`.
    temp10-productid = `HT-1096`.
    temp10-quantity = `18`.
    temp10-uom = `PC`.
    temp10-weightmeasure = `130`.
    temp10-weightunit = `G`.
    temp10-price = '39.00'.
    temp10-currencycode = `EUR`.
    temp10-productpicurl = `https://sdk.openui5.org/test-resources/sap/ui/documentation/sdk/images/HT-1096.jpg`.
    INSERT temp10 INTO TABLE temp9.
    temp10-name = `Lovely Sound Stereo`.
    temp10-productid = `HT-1097`.
    temp10-quantity = `21`.
    temp10-uom = `PC`.
    temp10-weightmeasure = `60`.
    temp10-weightunit = `G`.
    temp10-price = '29.00'.
    temp10-currencycode = `EUR`.
    temp10-productpicurl = `https://sdk.openui5.org/test-resources/sap/ui/documentation/sdk/images/HT-1097.jpg`.
    INSERT temp10 INTO TABLE temp9.
    temp10-name = `Smart Office`.
    temp10-productid = `HT-1100`.
    temp10-quantity = `25`.
    temp10-uom = `PC`.
    temp10-weightmeasure = `1.2`.
    temp10-weightunit = `KG`.
    temp10-price = '89.90'.
    temp10-currencycode = `EUR`.
    temp10-productpicurl = `https://sdk.openui5.org/test-resources/sap/ui/documentation/sdk/images/HT-1100.jpg`.
    INSERT temp10 INTO TABLE temp9.
    temp10-name = `Smart Design`.
    temp10-productid = `HT-1101`.
    temp10-quantity = `26`.
    temp10-uom = `PC`.
    temp10-weightmeasure = `0.8`.
    temp10-weightunit = `KG`.
    temp10-price = '79.90'.
    temp10-currencycode = `EUR`.
    temp10-productpicurl = `https://sdk.openui5.org/test-resources/sap/ui/documentation/sdk/images/HT-1101.jpg`.
    INSERT temp10 INTO TABLE temp9.
    temp10-name = `Smart Network`.
    temp10-productid = `HT-1102`.
    temp10-quantity = `28`.
    temp10-uom = `PC`.
    temp10-weightmeasure = `0.8`.
    temp10-weightunit = `KG`.
    temp10-price = '69.00'.
    temp10-currencycode = `EUR`.
    temp10-productpicurl = `https://sdk.openui5.org/test-resources/sap/ui/documentation/sdk/images/HT-1102.jpg`.
    INSERT temp10 INTO TABLE temp9.
    temp10-name = `Smart Multimedia`.
    temp10-productid = `HT-1103`.
    temp10-quantity = `9`.
    temp10-uom = `PC`.
    temp10-weightmeasure = `0.8`.
    temp10-weightunit = `KG`.
    temp10-price = '77.00'.
    temp10-currencycode = `EUR`.
    temp10-productpicurl = `https://sdk.openui5.org/test-resources/sap/ui/documentation/sdk/images/HT-1103.jpg`.
    INSERT temp10 INTO TABLE temp9.
    temp10-name = `Smart Games`.
    temp10-productid = `HT-1104`.
    temp10-quantity = `13`.
    temp10-uom = `PC`.
    temp10-weightmeasure = `1.1`.
    temp10-weightunit = `KG`.
    temp10-price = '55.00'.
    temp10-currencycode = `EUR`.
    temp10-productpicurl = `https://sdk.openui5.org/test-resources/sap/ui/documentation/sdk/images/HT-1104.jpg`.
    INSERT temp10 INTO TABLE temp9.
    temp10-name = `Smart Internet Antivirus`.
    temp10-productid = `HT-1105`.
    temp10-quantity = `17`.
    temp10-uom = `PC`.
    temp10-weightmeasure = `0.7`.
    temp10-weightunit = `KG`.
    temp10-price = '29.00'.
    temp10-currencycode = `EUR`.
    temp10-productpicurl = `https://sdk.openui5.org/test-resources/sap/ui/documentation/sdk/images/HT-1105.jpg`.
    INSERT temp10 INTO TABLE temp9.
    temp10-name = `Smart Firewall`.
    temp10-productid = `HT-1106`.
    temp10-quantity = `19`.
    temp10-uom = `PC`.
    temp10-weightmeasure = `0.9`.
    temp10-weightunit = `KG`.
    temp10-price = '34.00'.
    temp10-currencycode = `EUR`.
    temp10-productpicurl = `https://sdk.openui5.org/test-resources/sap/ui/documentation/sdk/images/HT-1106.jpg`.
    INSERT temp10 INTO TABLE temp9.
    temp10-name = `Smart Money`.
    temp10-productid = `HT-1107`.
    temp10-quantity = `18`.
    temp10-uom = `PC`.
    temp10-weightmeasure = `0.5`.
    temp10-weightunit = `KG`.
    temp10-price = '29.90'.
    temp10-currencycode = `EUR`.
    temp10-productpicurl = `https://sdk.openui5.org/test-resources/sap/ui/documentation/sdk/images/HT-1107.jpg`.
    INSERT temp10 INTO TABLE temp9.
    temp10-name = `PC Lock`.
    temp10-productid = `HT-1110`.
    temp10-quantity = `14`.
    temp10-uom = `PC`.
    temp10-weightmeasure = `0.03`.
    temp10-weightunit = `KG`.
    temp10-price = '8.90'.
    temp10-currencycode = `EUR`.
    temp10-productpicurl = `https://sdk.openui5.org/test-resources/sap/ui/documentation/sdk/images/HT-1110.jpg`.
    INSERT temp10 INTO TABLE temp9.
    temp10-name = `Notebook Lock`.
    temp10-productid = `HT-1111`.
    temp10-quantity = `20`.
    temp10-uom = `PC`.
    temp10-weightmeasure = `0.02`.
    temp10-weightunit = `KG`.
    temp10-price = '6.90'.
    temp10-currencycode = `EUR`.
    temp10-productpicurl = `https://sdk.openui5.org/test-resources/sap/ui/documentation/sdk/images/HT-1111.jpg`.
    INSERT temp10 INTO TABLE temp9.
    temp10-name = `Web cam reality`.
    temp10-productid = `HT-1112`.
    temp10-quantity = `27`.
    temp10-uom = `PC`.
    temp10-weightmeasure = `0.075`.
    temp10-weightunit = `KG`.
    temp10-price = '39.00'.
    temp10-currencycode = `EUR`.
    temp10-productpicurl = `https://sdk.openui5.org/test-resources/sap/ui/documentation/sdk/images/HT-1112.jpg`.
    INSERT temp10 INTO TABLE temp9.
    temp10-name = `Screen clean`.
    temp10-productid = `HT-1113`.
    temp10-quantity = `17`.
    temp10-uom = `PC`.
    temp10-weightmeasure = `0.05`.
    temp10-weightunit = `KG`.
    temp10-price = '2.30'.
    temp10-currencycode = `EUR`.
    temp10-productpicurl = `https://sdk.openui5.org/test-resources/sap/ui/documentation/sdk/images/HT-1113.jpg`.
    INSERT temp10 INTO TABLE temp9.
    temp10-name = `Fabric bag professional`.
    temp10-productid = `HT-1114`.
    temp10-quantity = `14`.
    temp10-uom = `PC`.
    temp10-weightmeasure = `1.8`.
    temp10-weightunit = `KG`.
    temp10-price = '31.00'.
    temp10-currencycode = `EUR`.
    temp10-productpicurl = `https://sdk.openui5.org/test-resources/sap/ui/documentation/sdk/images/HT-1114.jpg`.
    INSERT temp10 INTO TABLE temp9.
    temp10-name = `Wireless DSL Router`.
    temp10-productid = `HT-1115`.
    temp10-quantity = `16`.
    temp10-uom = `PC`.
    temp10-weightmeasure = `0.45`.
    temp10-weightunit = `KG`.
    temp10-price = '49.00'.
    temp10-currencycode = `EUR`.
    temp10-productpicurl = `https://sdk.openui5.org/test-resources/sap/ui/documentation/sdk/images/HT-1115.jpg`.
    INSERT temp10 INTO TABLE temp9.
    temp10-name = `Wireless DSL Router / Repeater`.
    temp10-productid = `HT-1116`.
    temp10-quantity = `12`.
    temp10-uom = `PC`.
    temp10-weightmeasure = `0.45`.
    temp10-weightunit = `KG`.
    temp10-price = '59.00'.
    temp10-currencycode = `EUR`.
    temp10-productpicurl = `https://sdk.openui5.org/test-resources/sap/ui/documentation/sdk/images/HT-1116.jpg`.
    INSERT temp10 INTO TABLE temp9.
    temp10-name = `Wireless DSL Router / Repeater and Print Server`.
    temp10-productid = `HT-1117`.
    temp10-quantity = `12`.
    temp10-uom = `PC`.
    temp10-weightmeasure = `0.45`.
    temp10-weightunit = `KG`.
    temp10-price = '69.00'.
    temp10-currencycode = `EUR`.
    temp10-productpicurl = `https://sdk.openui5.org/test-resources/sap/ui/documentation/sdk/images/HT-1117.jpg`.
    INSERT temp10 INTO TABLE temp9.
    temp10-name = `USB Stick`.
    temp10-productid = `HT-1118`.
    temp10-quantity = `14`.
    temp10-uom = `PC`.
    temp10-weightmeasure = `0.015`.
    temp10-weightunit = `KG`.
    temp10-price = '35.00'.
    temp10-currencycode = `EUR`.
    temp10-productpicurl = `https://sdk.openui5.org/test-resources/sap/ui/documentation/sdk/images/HT-1118.jpg`.
    INSERT temp10 INTO TABLE temp9.
    temp10-name = `Travel Adapter`.
    temp10-productid = `HT-1119`.
    temp10-quantity = `10`.
    temp10-uom = `PC`.
    temp10-weightmeasure = `88`.
    temp10-weightunit = `G`.
    temp10-price = '79.00'.
    temp10-currencycode = `EUR`.
    temp10-productpicurl = `https://sdk.openui5.org/test-resources/sap/ui/documentation/sdk/images/HT-1119.jpg`.
    INSERT temp10 INTO TABLE temp9.
    temp10-name = `Cordless Bluetooth Keyboard, english international`.
    temp10-productid = `HT-1120`.
    temp10-quantity = `13`.
    temp10-uom = `PC`.
    temp10-weightmeasure = `1`.
    temp10-weightunit = `KG`.
    temp10-price = '29.00'.
    temp10-currencycode = `EUR`.
    temp10-productpicurl = `https://sdk.openui5.org/test-resources/sap/ui/documentation/sdk/images/HT-1120.jpg`.
    INSERT temp10 INTO TABLE temp9.
    temp10-name = `Flat XXL`.
    temp10-productid = `HT-1137`.
    temp10-quantity = `10`.
    temp10-uom = `PC`.
    temp10-weightmeasure = `18`.
    temp10-weightunit = `KG`.
    temp10-price = '1430.00'.
    temp10-currencycode = `EUR`.
    temp10-productpicurl = `https://sdk.openui5.org/test-resources/sap/ui/documentation/sdk/images/HT-1137.jpg`.
    INSERT temp10 INTO TABLE temp9.
    temp10-name = `Pocket Mouse`.
    temp10-productid = `HT-1138`.
    temp10-quantity = `20`.
    temp10-uom = `PC`.
    temp10-weightmeasure = `0.02`.
    temp10-weightunit = `KG`.
    temp10-price = '23.00'.
    temp10-currencycode = `EUR`.
    temp10-productpicurl = `https://sdk.openui5.org/test-resources/sap/ui/documentation/sdk/images/HT-1138.jpg`.
    INSERT temp10 INTO TABLE temp9.
    temp10-name = `PC Power Station`.
    temp10-productid = `HT-1210`.
    temp10-quantity = `22`.
    temp10-uom = `PC`.
    temp10-weightmeasure = `2.3`.
    temp10-weightunit = `KG`.
    temp10-price = '2399.00'.
    temp10-currencycode = `EUR`.
    temp10-productpicurl = `https://sdk.openui5.org/test-resources/sap/ui/documentation/sdk/images/HT-1210.jpg`.
    INSERT temp10 INTO TABLE temp9.
    temp10-name = `Astro Laptop 1516`.
    temp10-productid = `HT-1251`.
    temp10-quantity = `23`.
    temp10-uom = `PC`.
    temp10-weightmeasure = `4.2`.
    temp10-weightunit = `KG`.
    temp10-price = '989.00'.
    temp10-currencycode = `EUR`.
    temp10-productpicurl = `https://sdk.openui5.org/test-resources/sap/ui/documentation/sdk/images/HT-1251.jpg`.
    INSERT temp10 INTO TABLE temp9.
    temp10-name = `Astro Phone 6`.
    temp10-productid = `HT-1252`.
    temp10-quantity = `28`.
    temp10-uom = `PC`.
    temp10-weightmeasure = `0.75`.
    temp10-weightunit = `KG`.
    temp10-price = '649.00'.
    temp10-currencycode = `EUR`.
    temp10-productpicurl = `https://sdk.openui5.org/test-resources/sap/ui/documentation/sdk/images/HT-1252.jpg`.
    INSERT temp10 INTO TABLE temp9.
    temp10-name = `Benda Laptop 1408`.
    temp10-productid = `HT-1253`.
    temp10-quantity = `27`.
    temp10-uom = `PC`.
    temp10-weightmeasure = `4.2`.
    temp10-weightunit = `KG`.
    temp10-price = '976.00'.
    temp10-currencycode = `EUR`.
    temp10-productpicurl = `https://sdk.openui5.org/test-resources/sap/ui/documentation/sdk/images/HT-1253.jpg`.
    INSERT temp10 INTO TABLE temp9.
    temp10-name = `Bending Screen 21HD`.
    temp10-productid = `HT-1254`.
    temp10-quantity = `23`.
    temp10-uom = `PC`.
    temp10-weightmeasure = `15`.
    temp10-weightunit = `KG`.
    temp10-price = '250.00'.
    temp10-currencycode = `EUR`.
    temp10-productpicurl = `https://sdk.openui5.org/test-resources/sap/ui/documentation/sdk/images/HT-1254.jpg`.
    INSERT temp10 INTO TABLE temp9.
    temp10-name = `Broad Screen 22HD`.
    temp10-productid = `HT-1255`.
    temp10-quantity = `5`.
    temp10-uom = `PC`.
    temp10-weightmeasure = `16`.
    temp10-weightunit = `KG`.
    temp10-price = '270.00'.
    temp10-currencycode = `EUR`.
    temp10-productpicurl = `https://sdk.openui5.org/test-resources/sap/ui/documentation/sdk/images/HT-1255.jpg`.
    INSERT temp10 INTO TABLE temp9.
    t_products = temp9.
    CLEAR temp11.
    temp11 = t_products.
    temp12-name = `Cerdik Phone 7`.
    temp12-productid = `HT-1256`.
    temp12-quantity = `19`.
    temp12-uom = `PC`.
    temp12-weightmeasure = `0.75`.
    temp12-weightunit = `KG`.
    temp12-price = '549.00'.
    temp12-currencycode = `EUR`.
    temp12-productpicurl = `https://sdk.openui5.org/test-resources/sap/ui/documentation/sdk/images/HT-1256.jpg`.
    INSERT temp12 INTO TABLE temp11.
    temp12-name = `Cepat Tablet 10.5`.
    temp12-productid = `HT-1257`.
    temp12-quantity = `17`.
    temp12-uom = `PC`.
    temp12-weightmeasure = `2.8`.
    temp12-weightunit = `KG`.
    temp12-price = '549.00'.
    temp12-currencycode = `EUR`.
    temp12-productpicurl = `https://sdk.openui5.org/test-resources/sap/ui/documentation/sdk/images/HT-1257.jpg`.
    INSERT temp12 INTO TABLE temp11.
    temp12-name = `Cepat Tablet 8`.
    temp12-productid = `HT-1258`.
    temp12-quantity = `24`.
    temp12-uom = `PC`.
    temp12-weightmeasure = `2.5`.
    temp12-weightunit = `KG`.
    temp12-price = '529.00'.
    temp12-currencycode = `EUR`.
    temp12-productpicurl = `https://sdk.openui5.org/test-resources/sap/ui/documentation/sdk/images/HT-1258.jpg`.
    INSERT temp12 INTO TABLE temp11.
    temp12-name = `Server Basic`.
    temp12-productid = `HT-1500`.
    temp12-quantity = `24`.
    temp12-uom = `PC`.
    temp12-weightmeasure = `18`.
    temp12-weightunit = `KG`.
    temp12-price = '5000.00'.
    temp12-currencycode = `EUR`.
    temp12-productpicurl = `https://sdk.openui5.org/test-resources/sap/ui/documentation/sdk/images/HT-1500.jpg`.
    INSERT temp12 INTO TABLE temp11.
    temp12-name = `Server Professional`.
    temp12-productid = `HT-1501`.
    temp12-quantity = `26`.
    temp12-uom = `PC`.
    temp12-weightmeasure = `25`.
    temp12-weightunit = `KG`.
    temp12-price = '15000.00'.
    temp12-currencycode = `EUR`.
    temp12-productpicurl = `https://sdk.openui5.org/test-resources/sap/ui/documentation/sdk/images/HT-1501.jpg`.
    INSERT temp12 INTO TABLE temp11.
    temp12-name = `Server Power Pro`.
    temp12-productid = `HT-1502`.
    temp12-quantity = `34`.
    temp12-uom = `PC`.
    temp12-weightmeasure = `35`.
    temp12-weightunit = `KG`.
    temp12-price = '25000.00'.
    temp12-currencycode = `EUR`.
    temp12-productpicurl = `https://sdk.openui5.org/test-resources/sap/ui/documentation/sdk/images/HT-1502.jpg`.
    INSERT temp12 INTO TABLE temp11.
    temp12-name = `Family PC Basic`.
    temp12-productid = `HT-1600`.
    temp12-quantity = `10`.
    temp12-uom = `PC`.
    temp12-weightmeasure = `4.8`.
    temp12-weightunit = `KG`.
    temp12-price = '600.00'.
    temp12-currencycode = `EUR`.
    temp12-productpicurl = `https://sdk.openui5.org/test-resources/sap/ui/documentation/sdk/images/HT-1600.jpg`.
    INSERT temp12 INTO TABLE temp11.
    temp12-name = `Family PC Pro`.
    temp12-productid = `HT-1601`.
    temp12-quantity = `20`.
    temp12-uom = `PC`.
    temp12-weightmeasure = `5.3`.
    temp12-weightunit = `KG`.
    temp12-price = '900.00'.
    temp12-currencycode = `EUR`.
    temp12-productpicurl = `https://sdk.openui5.org/test-resources/sap/ui/documentation/sdk/images/HT-1601.jpg`.
    INSERT temp12 INTO TABLE temp11.
    temp12-name = `Gaming Monster`.
    temp12-productid = `HT-1602`.
    temp12-quantity = `24`.
    temp12-uom = `PC`.
    temp12-weightmeasure = `5.9`.
    temp12-weightunit = `KG`.
    temp12-price = '1200.00'.
    temp12-currencycode = `EUR`.
    temp12-productpicurl = `https://sdk.openui5.org/test-resources/sap/ui/documentation/sdk/images/HT-1602.jpg`.
    INSERT temp12 INTO TABLE temp11.
    temp12-name = `Gaming Monster Pro`.
    temp12-productid = `HT-1603`.
    temp12-quantity = `25`.
    temp12-uom = `PC`.
    temp12-weightmeasure = `6.8`.
    temp12-weightunit = `KG`.
    temp12-price = '1700.00'.
    temp12-currencycode = `EUR`.
    temp12-productpicurl = `https://sdk.openui5.org/test-resources/sap/ui/documentation/sdk/images/HT-1603.jpg`.
    INSERT temp12 INTO TABLE temp11.
    temp12-name = `7" Widescreen Portable DVD Player w MP3`.
    temp12-productid = `HT-2000`.
    temp12-quantity = `20`.
    temp12-uom = `PC`.
    temp12-weightmeasure = `0.79`.
    temp12-weightunit = `KG`.
    temp12-price = '249.99'.
    temp12-currencycode = `EUR`.
    temp12-productpicurl = `https://sdk.openui5.org/test-resources/sap/ui/documentation/sdk/images/HT-2000.jpg`.
    INSERT temp12 INTO TABLE temp11.
    temp12-name = `10" Portable DVD player`.
    temp12-productid = `HT-2001`.
    temp12-quantity = `21`.
    temp12-uom = `PC`.
    temp12-weightmeasure = `0.84`.
    temp12-weightunit = `KG`.
    temp12-price = '449.99'.
    temp12-currencycode = `EUR`.
    temp12-productpicurl = `https://sdk.openui5.org/test-resources/sap/ui/documentation/sdk/images/HT-2001.jpg`.
    INSERT temp12 INTO TABLE temp11.
    temp12-name = `Portable DVD Player with 9" LCD Monitor`.
    temp12-productid = `HT-2002`.
    temp12-quantity = `50`.
    temp12-uom = `PC`.
    temp12-weightmeasure = `0.72`.
    temp12-weightunit = `KG`.
    temp12-price = '853.99'.
    temp12-currencycode = `EUR`.
    temp12-productpicurl = `https://sdk.openui5.org/test-resources/sap/ui/documentation/sdk/images/HT-2002.jpg`.
    INSERT temp12 INTO TABLE temp11.
    temp12-name = `CD/DVD case: 264 sleeves`.
    temp12-productid = `HT-2025`.
    temp12-quantity = `26`.
    temp12-uom = `PC`.
    temp12-weightmeasure = `0.65`.
    temp12-weightunit = `KG`.
    temp12-price = '44.99'.
    temp12-currencycode = `EUR`.
    temp12-productpicurl = `https://sdk.openui5.org/test-resources/sap/ui/documentation/sdk/images/HT-2025.jpg`.
    INSERT temp12 INTO TABLE temp11.
    temp12-name = `Audio/Video Cable Kit - 4m`.
    temp12-productid = `HT-2026`.
    temp12-quantity = `16`.
    temp12-uom = `PC`.
    temp12-weightmeasure = `0.2`.
    temp12-weightunit = `KG`.
    temp12-price = '29.99'.
    temp12-currencycode = `EUR`.
    temp12-productpicurl = `https://sdk.openui5.org/test-resources/sap/ui/documentation/sdk/images/HT-2026.jpg`.
    INSERT temp12 INTO TABLE temp11.
    temp12-name = `Removable CD/DVD Laser Labels`.
    temp12-productid = `HT-2027`.
    temp12-quantity = `25`.
    temp12-uom = `PC`.
    temp12-weightmeasure = `0.15`.
    temp12-weightunit = `KG`.
    temp12-price = '8.99'.
    temp12-currencycode = `EUR`.
    temp12-productpicurl = `https://sdk.openui5.org/test-resources/sap/ui/documentation/sdk/images/HT-2027.jpg`.
    INSERT temp12 INTO TABLE temp11.
    temp12-name = `Beam Breaker B-1`.
    temp12-productid = `HT-6100`.
    temp12-quantity = `32`.
    temp12-uom = `PC`.
    temp12-weightmeasure = `1.7`.
    temp12-weightunit = `KG`.
    temp12-price = '469.00'.
    temp12-currencycode = `EUR`.
    temp12-productpicurl = `https://sdk.openui5.org/test-resources/sap/ui/documentation/sdk/images/HT-6100.jpg`.
    INSERT temp12 INTO TABLE temp11.
    temp12-name = `Beam Breaker B-2`.
    temp12-productid = `HT-6101`.
    temp12-quantity = `18`.
    temp12-uom = `PC`.
    temp12-weightmeasure = `2`.
    temp12-weightunit = `KG`.
    temp12-price = '679.00'.
    temp12-currencycode = `EUR`.
    temp12-productpicurl = `https://sdk.openui5.org/test-resources/sap/ui/documentation/sdk/images/HT-6101.jpg`.
    INSERT temp12 INTO TABLE temp11.
    temp12-name = `Beam Breaker B-3`.
    temp12-productid = `HT-6102`.
    temp12-quantity = `16`.
    temp12-uom = `PC`.
    temp12-weightmeasure = `2.5`.
    temp12-weightunit = `KG`.
    temp12-price = '889.00'.
    temp12-currencycode = `EUR`.
    temp12-productpicurl = `https://sdk.openui5.org/test-resources/sap/ui/documentation/sdk/images/HT-6102.jpg`.
    INSERT temp12 INTO TABLE temp11.
    temp12-name = `Play Movie`.
    temp12-productid = `HT-6110`.
    temp12-quantity = `15`.
    temp12-uom = `PC`.
    temp12-weightmeasure = `2.4`.
    temp12-weightunit = `KG`.
    temp12-price = '130.00'.
    temp12-currencycode = `EUR`.
    temp12-productpicurl = `https://sdk.openui5.org/test-resources/sap/ui/documentation/sdk/images/HT-6110.jpg`.
    INSERT temp12 INTO TABLE temp11.
    temp12-name = `Record Movie`.
    temp12-productid = `HT-6111`.
    temp12-quantity = `24`.
    temp12-uom = `PC`.
    temp12-weightmeasure = `3.1`.
    temp12-weightunit = `KG`.
    temp12-price = '288.00'.
    temp12-currencycode = `EUR`.
    temp12-productpicurl = `https://sdk.openui5.org/test-resources/sap/ui/documentation/sdk/images/HT-6111.jpg`.
    INSERT temp12 INTO TABLE temp11.
    temp12-name = `ITelo MusicStick`.
    temp12-productid = `HT-6120`.
    temp12-quantity = `15`.
    temp12-uom = `PC`.
    temp12-weightmeasure = `134`.
    temp12-weightunit = `G`.
    temp12-price = '45.00'.
    temp12-currencycode = `EUR`.
    temp12-productpicurl = `https://sdk.openui5.org/test-resources/sap/ui/documentation/sdk/images/HT-6120.jpg`.
    INSERT temp12 INTO TABLE temp11.
    temp12-name = `ITelo Jog-Mate`.
    temp12-productid = `HT-6121`.
    temp12-quantity = `24`.
    temp12-uom = `PC`.
    temp12-weightmeasure = `134`.
    temp12-weightunit = `G`.
    temp12-price = '63.00'.
    temp12-currencycode = `EUR`.
    temp12-productpicurl = `https://sdk.openui5.org/test-resources/sap/ui/documentation/sdk/images/HT-6121.jpg`.
    INSERT temp12 INTO TABLE temp11.
    temp12-name = `Power Pro Player 40`.
    temp12-productid = `HT-6122`.
    temp12-quantity = `23`.
    temp12-uom = `PC`.
    temp12-weightmeasure = `266`.
    temp12-weightunit = `G`.
    temp12-price = '167.00'.
    temp12-currencycode = `EUR`.
    temp12-productpicurl = `https://sdk.openui5.org/test-resources/sap/ui/documentation/sdk/images/HT-6122.jpg`.
    INSERT temp12 INTO TABLE temp11.
    temp12-name = `Power Pro Player 80`.
    temp12-productid = `HT-6123`.
    temp12-quantity = `13`.
    temp12-uom = `PC`.
    temp12-weightmeasure = `267`.
    temp12-weightunit = `G`.
    temp12-price = '299.00'.
    temp12-currencycode = `EUR`.
    temp12-productpicurl = `https://sdk.openui5.org/test-resources/sap/ui/documentation/sdk/images/HT-6123.jpg`.
    INSERT temp12 INTO TABLE temp11.
    temp12-name = `Flat Watch HD32`.
    temp12-productid = `HT-6130`.
    temp12-quantity = `16`.
    temp12-uom = `PC`.
    temp12-weightmeasure = `2.6`.
    temp12-weightunit = `KG`.
    temp12-price = '1459.00'.
    temp12-currencycode = `EUR`.
    temp12-productpicurl = `https://sdk.openui5.org/test-resources/sap/ui/documentation/sdk/images/HT-6130.jpg`.
    INSERT temp12 INTO TABLE temp11.
    temp12-name = `Flat Watch HD37`.
    temp12-productid = `HT-6131`.
    temp12-quantity = `14`.
    temp12-uom = `PC`.
    temp12-weightmeasure = `2.2`.
    temp12-weightunit = `KG`.
    temp12-price = '1199.00'.
    temp12-currencycode = `EUR`.
    temp12-productpicurl = `https://sdk.openui5.org/test-resources/sap/ui/documentation/sdk/images/HT-6131.jpg`.
    INSERT temp12 INTO TABLE temp11.
    temp12-name = `Flat Watch HD41`.
    temp12-productid = `HT-6132`.
    temp12-quantity = `13`.
    temp12-uom = `PC`.
    temp12-weightmeasure = `1.8`.
    temp12-weightunit = `KG`.
    temp12-price = '899.00'.
    temp12-currencycode = `EUR`.
    temp12-productpicurl = `https://sdk.openui5.org/test-resources/sap/ui/documentation/sdk/images/HT-6132.jpg`.
    INSERT temp12 INTO TABLE temp11.
    temp12-name = `Copperberry`.
    temp12-productid = `HT-7000`.
    temp12-quantity = `5`.
    temp12-uom = `PC`.
    temp12-weightmeasure = `0.5`.
    temp12-weightunit = `KG`.
    temp12-price = '549.00'.
    temp12-currencycode = `EUR`.
    temp12-productpicurl = `https://sdk.openui5.org/test-resources/sap/ui/documentation/sdk/images/HT-7000.jpg`.
    INSERT temp12 INTO TABLE temp11.
    temp12-name = `Silverberry`.
    temp12-productid = `HT-7010`.
    temp12-quantity = `9`.
    temp12-uom = `PC`.
    temp12-weightmeasure = `0.5`.
    temp12-weightunit = `KG`.
    temp12-price = '549.00'.
    temp12-currencycode = `EUR`.
    temp12-productpicurl = `https://sdk.openui5.org/test-resources/sap/ui/documentation/sdk/images/HT-7010.jpg`.
    INSERT temp12 INTO TABLE temp11.
    temp12-name = `Goldberry`.
    temp12-productid = `HT-7020`.
    temp12-quantity = `11`.
    temp12-uom = `PC`.
    temp12-weightmeasure = `0.5`.
    temp12-weightunit = `KG`.
    temp12-price = '549.00'.
    temp12-currencycode = `EUR`.
    temp12-productpicurl = `https://sdk.openui5.org/test-resources/sap/ui/documentation/sdk/images/HT-7020.jpg`.
    INSERT temp12 INTO TABLE temp11.
    temp12-name = `Platinberry`.
    temp12-productid = `HT-7030`.
    temp12-quantity = `12`.
    temp12-uom = `PC`.
    temp12-weightmeasure = `0.5`.
    temp12-weightunit = `KG`.
    temp12-price = '549.00'.
    temp12-currencycode = `EUR`.
    temp12-productpicurl = `https://sdk.openui5.org/test-resources/sap/ui/documentation/sdk/images/HT-7030.jpg`.
    INSERT temp12 INTO TABLE temp11.
    temp12-name = `ITelO FlexTop I4000`.
    temp12-productid = `HT-8000`.
    temp12-quantity = `11`.
    temp12-uom = `PC`.
    temp12-weightmeasure = `4`.
    temp12-weightunit = `KG`.
    temp12-price = '799.00'.
    temp12-currencycode = `EUR`.
    temp12-productpicurl = `https://sdk.openui5.org/test-resources/sap/ui/documentation/sdk/images/HT-8000.jpg`.
    INSERT temp12 INTO TABLE temp11.
    temp12-name = `ITelO FlexTop I6300c`.
    temp12-productid = `HT-8001`.
    temp12-quantity = `20`.
    temp12-uom = `PC`.
    temp12-weightmeasure = `4.2`.
    temp12-weightunit = `KG`.
    temp12-price = '799.00'.
    temp12-currencycode = `EUR`.
    temp12-productpicurl = `https://sdk.openui5.org/test-resources/sap/ui/documentation/sdk/images/HT-8001.jpg`.
    INSERT temp12 INTO TABLE temp11.
    temp12-name = `ITelO FlexTop I9100`.
    temp12-productid = `HT-8002`.
    temp12-quantity = `20`.
    temp12-uom = `PC`.
    temp12-weightmeasure = `3.5`.
    temp12-weightunit = `KG`.
    temp12-price = '1199.00'.
    temp12-currencycode = `EUR`.
    temp12-productpicurl = `https://sdk.openui5.org/test-resources/sap/ui/documentation/sdk/images/HT-8002.jpg`.
    INSERT temp12 INTO TABLE temp11.
    temp12-name = `ITelO FlexTop I9800`.
    temp12-productid = `HT-8003`.
    temp12-quantity = `22`.
    temp12-uom = `PC`.
    temp12-weightmeasure = `3.8`.
    temp12-weightunit = `KG`.
    temp12-price = '1388.00'.
    temp12-currencycode = `EUR`.
    temp12-productpicurl = `https://sdk.openui5.org/test-resources/sap/ui/documentation/sdk/images/HT-8003.jpg`.
    INSERT temp12 INTO TABLE temp11.
    temp12-name = `Smartphone Leather Case`.
    temp12-productid = `HT-9991`.
    temp12-quantity = `12`.
    temp12-uom = `PC`.
    temp12-weightmeasure = `0.02`.
    temp12-weightunit = `KG`.
    temp12-price = '25.00'.
    temp12-currencycode = `EUR`.
    temp12-productpicurl = `https://sdk.openui5.org/test-resources/sap/ui/documentation/sdk/images/HT-9991.jpg`.
    INSERT temp12 INTO TABLE temp11.
    temp12-name = `Smartphone Alpha`.
    temp12-productid = `HT-9992`.
    temp12-quantity = `13`.
    temp12-uom = `PC`.
    temp12-weightmeasure = `0.75`.
    temp12-weightunit = `KG`.
    temp12-price = '599.00'.
    temp12-currencycode = `EUR`.
    temp12-productpicurl = `https://sdk.openui5.org/test-resources/sap/ui/documentation/sdk/images/HT-9992.jpg`.
    INSERT temp12 INTO TABLE temp11.
    temp12-name = `Mini Tablet`.
    temp12-productid = `HT-9993`.
    temp12-quantity = `10`.
    temp12-uom = `PC`.
    temp12-weightmeasure = `3.8`.
    temp12-weightunit = `KG`.
    temp12-price = '833.00'.
    temp12-currencycode = `EUR`.
    temp12-productpicurl = `https://sdk.openui5.org/test-resources/sap/ui/documentation/sdk/images/HT-9993.jpg`.
    INSERT temp12 INTO TABLE temp11.
    temp12-name = `Camcorder View`.
    temp12-productid = `HT-9994`.
    temp12-quantity = `50`.
    temp12-uom = `PC`.
    temp12-weightmeasure = `3.8`.
    temp12-weightunit = `KG`.
    temp12-price = '1388.00'.
    temp12-currencycode = `EUR`.
    temp12-productpicurl = `https://sdk.openui5.org/test-resources/sap/ui/documentation/sdk/images/HT-9994.jpg`.
    INSERT temp12 INTO TABLE temp11.
    temp12-name = `Tablet Pouch`.
    temp12-productid = `HT-9995`.
    temp12-quantity = `34`.
    temp12-uom = `PC`.
    temp12-weightmeasure = `0.03`.
    temp12-weightunit = `KG`.
    temp12-price = '20.00'.
    temp12-currencycode = `EUR`.
    temp12-productpicurl = `https://sdk.openui5.org/test-resources/sap/ui/documentation/sdk/images/HT-9995.jpg`.
    INSERT temp12 INTO TABLE temp11.
    temp12-name = `Tablet Pouch`.
    temp12-productid = `HT-9996`.
    temp12-quantity = `34`.
    temp12-uom = `PC`.
    temp12-weightmeasure = `0.03`.
    temp12-weightunit = `KG`.
    temp12-price = '20.00'.
    temp12-currencycode = `EUR`.
    temp12-productpicurl = `https://sdk.openui5.org/test-resources/sap/ui/documentation/sdk/images/HT-9996.jpg`.
    INSERT temp12 INTO TABLE temp11.
    temp12-name = `e-Book Reader ReadMe`.
    temp12-productid = `HT-9997`.
    temp12-quantity = `23`.
    temp12-uom = `PC`.
    temp12-weightmeasure = `3.8`.
    temp12-weightunit = `KG`.
    temp12-price = '33.00'.
    temp12-currencycode = `EUR`.
    temp12-productpicurl = `https://sdk.openui5.org/test-resources/sap/ui/documentation/sdk/images/HT-9997.jpg`.
    INSERT temp12 INTO TABLE temp11.
    temp12-name = `Smartphone Beta`.
    temp12-productid = `HT-9998`.
    temp12-quantity = `21`.
    temp12-uom = `PC`.
    temp12-weightmeasure = `0.75`.
    temp12-weightunit = `KG`.
    temp12-price = '30.00'.
    temp12-currencycode = `EUR`.
    temp12-productpicurl = `https://sdk.openui5.org/test-resources/sap/ui/documentation/sdk/images/HT-9998.jpg`.
    INSERT temp12 INTO TABLE temp11.
    temp12-name = `Maxi Tablet`.
    temp12-productid = `HT-9999`.
    temp12-quantity = `20`.
    temp12-uom = `PC`.
    temp12-weightmeasure = `3.8`.
    temp12-weightunit = `KG`.
    temp12-price = '749.00'.
    temp12-currencycode = `EUR`.
    temp12-productpicurl = `https://sdk.openui5.org/test-resources/sap/ui/documentation/sdk/images/HT-9999.jpg`.
    INSERT temp12 INTO TABLE temp11.
    temp12-name = `Flyer`.
    temp12-productid = `PF-1000`.
    temp12-quantity = `33`.
    temp12-uom = `PC`.
    temp12-weightmeasure = `0.01`.
    temp12-weightunit = `KG`.
    temp12-price = '0.00'.
    temp12-currencycode = `EUR`.
    temp12-productpicurl = `https://sdk.openui5.org/test-resources/sap/ui/documentation/sdk/images/PF-1000.jpg`.
    INSERT temp12 INTO TABLE temp11.
    t_products = temp11.

  ENDMETHOD.

ENDCLASS.
