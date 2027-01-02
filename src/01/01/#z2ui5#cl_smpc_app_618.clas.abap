" @keywords icontabbar icon tab bar sap.m icontabbarprocess icontabfilter icontabseparator table overflowtoolbar label column
" @summary In this example, the Icon Tab Bar is used to apply filters on the same content along a business process.
" @origin sap.m.sample.IconTabBarProcess - https://sdk.openui5.org/entity/sap.m.IconTabBar/sample/sap.m.sample.IconTabBarProcess (evidence: live 2026-11-15 - part of a collective run; code changed since)
CLASS /z2ui5/cl_smpc_app_618 DEFINITION PUBLIC.

  PUBLIC SECTION.
    INTERFACES /z2ui5/if_app.

    TYPES:
      BEGIN OF ty_s_product,
        name          TYPE string,
        productid     TYPE string,
        suppliername  TYPE string,
        width         TYPE string,
        depth         TYPE string,
        height        TYPE string,
        dimunit       TYPE string,
        weightmeasure TYPE string,
        weightunit    TYPE string,
        " Formatter.weightState, computed in the backend (thin frontend)
        weight_state  TYPE string,
        price         TYPE string,
        currencycode  TYPE string,
      END OF ty_s_product.
    TYPES ty_t_product TYPE STANDARD TABLE OF ty_s_product WITH DEFAULT KEY.

    DATA t_products TYPE ty_t_product.

    " ProductCollectionStats/Counts - what the four tab filters show
    DATA count_ok         TYPE string.
    DATA count_heavy      TYPE string.
    DATA count_overweight TYPE string.

  PROTECTED SECTION.
    DATA client      TYPE REF TO /z2ui5/if_client.
    DATA count_total TYPE string.

    " PROTECTED, not PRIVATE: the app's state is serialized into the draft with
    " CALL TRANSFORMATION id, and the transpiled runtime's re-implementation of
    " it walks the attributes with a dynamic ASSIGN obj->(name), which cannot
    " reach a PRIVATE one - it asserts, and every roundtrip 500s with
    " ASSERTION_FAILED (e2e-caught 2026-08-22)
    DATA t_all TYPE ty_t_product.

    METHODS view_display.
    METHODS on_event.
    METHODS filter_apply.
    METHODS model_init.

  PRIVATE SECTION.
ENDCLASS.


CLASS /z2ui5/cl_smpc_app_618 IMPLEMENTATION.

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
    DATA panel TYPE REF TO /z2ui5/cl_ui5_view_builder.
    DATA bar TYPE REF TO /z2ui5/cl_ui5_view_builder.
    DATA table TYPE REF TO /z2ui5/cl_ui5_view_builder.
    view = /z2ui5/cl_ui5_view_builder=>factory( ).

    panel = view->ele( n = `View` ns = `mvc`
        )->a( n = `xmlns`     v = `sap.m`
        )->a( n = `xmlns:mvc` v = `sap.ui.core.mvc` ).

    bar = panel->ele( `IconTabBar`
        )->a( n = `id`     v = `idIconTabBar`
        )->a( n = `class`  v = `sapUiResponsiveContentPadding`
        )->a( n = `select` v = client->_event( val = `FILTER` arg = `${$parameters>/key}` ) ).

    bar->ele( `items`
        )->tag( `IconTabFilter`
            )->a( n = `icon`      v = `sap-icon://begin`
            )->a( n = `iconColor` v = `Positive`
            )->a( n = `design`    v = `Horizontal`
            )->a( n = `count`     v = client->_bind( count_ok )
            )->a( n = `text`      v = `Confirm Ok`
            )->a( n = `key`       v = `Ok`
        )->tag( `IconTabSeparator`
            )->a( n = `icon` v = `sap-icon://open-command-field`
        )->tag( `IconTabFilter`
            )->a( n = `icon`      v = `sap-icon://compare`
            )->a( n = `iconColor` v = `Critical`
            )->a( n = `design`    v = `Horizontal`
            )->a( n = `count`     v = client->_bind( count_heavy )
            )->a( n = `text`      v = `Check Heavys`
            )->a( n = `key`       v = `Heavy`
        )->tag( `IconTabSeparator`
            )->a( n = `icon` v = `sap-icon://open-command-field`
        )->tag( `IconTabFilter`
            )->a( n = `icon`      v = `sap-icon://inventory`
            )->a( n = `iconColor` v = `Negative`
            )->a( n = `design`    v = `Horizontal`
            )->a( n = `count`     v = client->_bind( count_overweight )
            )->a( n = `text`      v = `Claim Overweights`
            )->a( n = `key`       v = `Overweight`

    )->end( ).

    table = bar->ele( `content`
        )->ele( `Table`
            )->a( n = `id`             v = `productsTable`
            )->a( n = `inset`          v = `false`
            )->a( n = `showSeparators` v = `Inner`
            )->a( n = `headerText`     v = `Products`
            " the rows binding carries a sorter on Name; a thin frontend sorts
            " the data it sends (app 298 idiom)
            )->a( n = `items`          v = client->_bind( t_products ) ).

    table->ele( `infoToolbar`
        )->ele( `OverflowToolbar`
            )->tag( `Label`
                )->a( n = `text` v = `Wide range of available products`

        )->end(
    )->end( ).

    table->ele( `columns`
        )->ele( `Column`
            )->a( n = `width` v = `12em`
            )->tag( `Text`
                )->a( n = `text` v = `Product`

        )->end(
        )->ele( `Column`
            )->a( n = `minScreenWidth` v = `Tablet`
            )->a( n = `demandPopin`    v = `true`
            )->tag( `Text`
                )->a( n = `text` v = `Supplier`

        )->end(
        )->ele( `Column`
            )->a( n = `minScreenWidth` v = `Desktop`
            )->a( n = `demandPopin`    v = `true`
            )->a( n = `hAlign`         v = `End`
            )->tag( `Text`
                )->a( n = `text` v = `Dimensions`

        )->end(
        )->ele( `Column`
            )->a( n = `minScreenWidth` v = `Desktop`
            )->a( n = `demandPopin`    v = `true`
            )->a( n = `hAlign`         v = `Center`
            )->tag( `Text`
                )->a( n = `text` v = `Weight`

        )->end(
        )->ele( `Column`
            )->a( n = `hAlign` v = `End`
            )->tag( `Text`
                )->a( n = `text` v = `Price`

        )->end(
    )->end( ).

    table->ele( `items`
        )->ele( `ColumnListItem`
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
                    )->a( n = `state`  v = `{= ${WEIGHT_STATE} || 'None' }`
                )->tag( `ObjectNumber`
                    )->a( n = `number` v = |\{ parts:[\{path:'PRICE'\},\{path:'CURRENCYCODE'\}],| &&
                                           | type: 'sap.ui.model.type.Currency', formatOptions: \{showMeasure: false\} \}|
                    )->a( n = `unit`   v = `{CURRENCYCODE}`

            )->end(
        )->end(
    )->end( ).

    client->view_display( view->stringify( ) ).

  ENDMETHOD.


  METHOD on_event.

    IF client->get_event( ) = `FILTER`.
      filter_apply( ).
    ENDIF.

  ENDMETHOD.


  METHOD filter_apply.

    DATA t_keep TYPE ty_t_product.

    " onFilterSelect: the picked tab's weight range; a thin frontend filters
    " the data it sends rather than the binding (app 298 idiom)
    DATA key TYPE string.
    DATA temp1 TYPE /z2ui5/cl_smpc_app_618=>ty_t_product.
    DATA row LIKE LINE OF t_products.
      DATA temp2 TYPE decfloat34.
        DATA temp4 TYPE decfloat34.
        DATA temp5 TYPE decfloat34.
      DATA kg LIKE temp2.
      DATA temp3 TYPE abap_bool.
          DATA temp6 TYPE xsdboolean.
          DATA temp7 TYPE xsdboolean.
          DATA temp8 TYPE xsdboolean.
      DATA keep LIKE temp3.
    key = client->get_event_arg( ).

    t_products = t_all.
    IF key IS INITIAL.
      RETURN.
    ENDIF.

    " the sample OR-s a KG filter with a G one, each AND-ed with its own bounds
    " (1 / 5 kg, 1000 / 5000 g); comparing in kilograms is the same partition.
    " Collected rather than deleted in place: DELETE ... INDEX sy-tabix inside
    " a LOOP over the same table shifts the rows under the loop's own cursor -
    " on a system it silently SKIPS the row after each deletion, on the
    " transpiled backend it raises TABLE_INVALID_INDEX (app 298, 2026-08-17)
    CLEAR temp1.
    t_keep = temp1.
    LOOP AT t_products INTO row.
      IF row-weightunit = `G`.
        temp4 = row-weightmeasure.
        temp2 = temp4 / 1000.
      ELSE.
        temp5 = row-weightmeasure.
        temp2 = temp5.
      ENDIF.
      kg = temp2.
      CASE key.
        WHEN `Ok`.
          temp6 = boolc( kg < 1 ).
          temp3 = temp6.
        WHEN `Heavy`.
          temp7 = boolc( kg >= 1 AND kg <= 5 ).
          temp3 = temp7.
        WHEN `Overweight`.
          temp8 = boolc( kg > 5 ).
          temp3 = temp8.
        WHEN OTHERS.
          temp3 = abap_true.
      ENDCASE.
      keep = temp3.
      IF keep = abap_true.
        INSERT row INTO TABLE t_keep.
      ENDIF.
    ENDLOOP.
    t_products = t_keep.

  ENDMETHOD.


  METHOD model_init.
    DATA temp4 TYPE /z2ui5/cl_smpc_app_618=>ty_t_product.
    DATA temp5 LIKE LINE OF temp4.
    DATA temp6 TYPE /z2ui5/cl_smpc_app_618=>ty_t_product.
    DATA temp7 LIKE LINE OF temp6.

    " sap/ui/demo/mock/products.json /ProductCollectionStats/Counts
    " the counts are composed '<n> of <total>' in the sample's own binding
    count_total      = `123`.
    count_ok         = |53 of { count_total }|.
    count_heavy      = |51 of { count_total }|.
    count_overweight = |19 of { count_total }|.

    " /ProductCollection, seeded verbatim; weight_state is Formatter.weightState
    " over the row's own measure and unit, computed here rather than in the view
    CLEAR temp4.
    temp5-name = `Notebook Basic 15`.
    temp5-productid = `HT-1000`.
    temp5-suppliername = `Very Best Screens`.
    temp5-width = `30`.
    temp5-depth = `18`.
    temp5-height = `3`.
    temp5-dimunit = `cm`.
    temp5-weightmeasure = `4.2`.
    temp5-weightunit = `KG`.
    temp5-weight_state = `Warning`.
    temp5-price = `956`.
    temp5-currencycode = `EUR`.
    INSERT temp5 INTO TABLE temp4.
    temp5-name = `Notebook Basic 17`.
    temp5-productid = `HT-1001`.
    temp5-suppliername = `Very Best Screens`.
    temp5-width = `29`.
    temp5-depth = `17`.
    temp5-height = `3.1`.
    temp5-dimunit = `cm`.
    temp5-weightmeasure = `4.5`.
    temp5-weightunit = `KG`.
    temp5-weight_state = `Warning`.
    temp5-price = `1249`.
    temp5-currencycode = `EUR`.
    INSERT temp5 INTO TABLE temp4.
    temp5-name = `Notebook Basic 18`.
    temp5-productid = `HT-1002`.
    temp5-suppliername = `Very Best Screens`.
    temp5-width = `28`.
    temp5-depth = `19`.
    temp5-height = `2.5`.
    temp5-dimunit = `cm`.
    temp5-weightmeasure = `4.2`.
    temp5-weightunit = `KG`.
    temp5-weight_state = `Warning`.
    temp5-price = `1570`.
    temp5-currencycode = `EUR`.
    INSERT temp5 INTO TABLE temp4.
    temp5-name = `Notebook Basic 19`.
    temp5-productid = `HT-1003`.
    temp5-suppliername = `Smartcards`.
    temp5-width = `32`.
    temp5-depth = `21`.
    temp5-height = `4`.
    temp5-dimunit = `cm`.
    temp5-weightmeasure = `4.2`.
    temp5-weightunit = `KG`.
    temp5-weight_state = `Warning`.
    temp5-price = `1650`.
    temp5-currencycode = `EUR`.
    INSERT temp5 INTO TABLE temp4.
    temp5-name = `ITelO Vault`.
    temp5-productid = `HT-1007`.
    temp5-suppliername = `Technocom`.
    temp5-width = `32`.
    temp5-depth = `22`.
    temp5-height = `3`.
    temp5-dimunit = `cm`.
    temp5-weightmeasure = `0.2`.
    temp5-weightunit = `KG`.
    temp5-weight_state = `Success`.
    temp5-price = `299`.
    temp5-currencycode = `EUR`.
    INSERT temp5 INTO TABLE temp4.
    temp5-name = `Notebook Professional 15`.
    temp5-productid = `HT-1010`.
    temp5-suppliername = `Very Best Screens`.
    temp5-width = `33`.
    temp5-depth = `20`.
    temp5-height = `3`.
    temp5-dimunit = `cm`.
    temp5-weightmeasure = `4.3`.
    temp5-weightunit = `KG`.
    temp5-weight_state = `Warning`.
    temp5-price = `1999`.
    temp5-currencycode = `EUR`.
    INSERT temp5 INTO TABLE temp4.
    temp5-name = `Notebook Professional 17`.
    temp5-productid = `HT-1011`.
    temp5-suppliername = `Very Best Screens`.
    temp5-width = `33`.
    temp5-depth = `23`.
    temp5-height = `2`.
    temp5-dimunit = `cm`.
    temp5-weightmeasure = `4.1`.
    temp5-weightunit = `KG`.
    temp5-weight_state = `Warning`.
    temp5-price = `2299`.
    temp5-currencycode = `EUR`.
    INSERT temp5 INTO TABLE temp4.
    temp5-name = `ITelO Vault Net`.
    temp5-productid = `HT-1020`.
    temp5-suppliername = `Technocom`.
    temp5-width = `10`.
    temp5-depth = `1.8`.
    temp5-height = `17`.
    temp5-dimunit = `cm`.
    temp5-weightmeasure = `0.16`.
    temp5-weightunit = `KG`.
    temp5-weight_state = `Success`.
    temp5-price = `459`.
    temp5-currencycode = `EUR`.
    INSERT temp5 INTO TABLE temp4.
    temp5-name = `ITelO Vault SAT`.
    temp5-productid = `HT-1021`.
    temp5-suppliername = `Technocom`.
    temp5-width = `11`.
    temp5-depth = `1.7`.
    temp5-height = `18`.
    temp5-dimunit = `cm`.
    temp5-weightmeasure = `0.18`.
    temp5-weightunit = `KG`.
    temp5-weight_state = `Success`.
    temp5-price = `149`.
    temp5-currencycode = `EUR`.
    INSERT temp5 INTO TABLE temp4.
    temp5-name = `Comfort Easy`.
    temp5-productid = `HT-1022`.
    temp5-suppliername = `Technocom`.
    temp5-width = `84`.
    temp5-depth = `1.5`.
    temp5-height = `14`.
    temp5-dimunit = `cm`.
    temp5-weightmeasure = `0.2`.
    temp5-weightunit = `KG`.
    temp5-weight_state = `Success`.
    temp5-price = `1679`.
    temp5-currencycode = `EUR`.
    INSERT temp5 INTO TABLE temp4.
    temp5-name = `Comfort Senior`.
    temp5-productid = `HT-1023`.
    temp5-suppliername = `Technocom`.
    temp5-width = `80`.
    temp5-depth = `1.6`.
    temp5-height = `13`.
    temp5-dimunit = `cm`.
    temp5-weightmeasure = `0.8`.
    temp5-weightunit = `KG`.
    temp5-weight_state = `Success`.
    temp5-price = `512`.
    temp5-currencycode = `EUR`.
    INSERT temp5 INTO TABLE temp4.
    temp5-name = `Ergo Screen E-I`.
    temp5-productid = `HT-1030`.
    temp5-suppliername = `Very Best Screens`.
    temp5-width = `37`.
    temp5-depth = `12`.
    temp5-height = `36`.
    temp5-dimunit = `cm`.
    temp5-weightmeasure = `21`.
    temp5-weightunit = `KG`.
    temp5-weight_state = `Error`.
    temp5-price = `230`.
    temp5-currencycode = `EUR`.
    INSERT temp5 INTO TABLE temp4.
    temp5-name = `Ergo Screen E-II`.
    temp5-productid = `HT-1031`.
    temp5-suppliername = `Very Best Screens`.
    temp5-width = `40.8`.
    temp5-depth = `19`.
    temp5-height = `43`.
    temp5-dimunit = `cm`.
    temp5-weightmeasure = `21`.
    temp5-weightunit = `KG`.
    temp5-weight_state = `Error`.
    temp5-price = `285`.
    temp5-currencycode = `EUR`.
    INSERT temp5 INTO TABLE temp4.
    temp5-name = `Ergo Screen E-III`.
    temp5-productid = `HT-1032`.
    temp5-suppliername = `Very Best Screens`.
    temp5-width = `40.8`.
    temp5-depth = `19`.
    temp5-height = `43`.
    temp5-dimunit = `cm`.
    temp5-weightmeasure = `21`.
    temp5-weightunit = `KG`.
    temp5-weight_state = `Error`.
    temp5-price = `345`.
    temp5-currencycode = `EUR`.
    INSERT temp5 INTO TABLE temp4.
    temp5-name = `Flat Basic`.
    temp5-productid = `HT-1035`.
    temp5-suppliername = `Very Best Screens`.
    temp5-width = `39`.
    temp5-depth = `20`.
    temp5-height = `41`.
    temp5-dimunit = `cm`.
    temp5-weightmeasure = `14`.
    temp5-weightunit = `KG`.
    temp5-weight_state = `Error`.
    temp5-price = `399`.
    temp5-currencycode = `EUR`.
    INSERT temp5 INTO TABLE temp4.
    temp5-name = `Flat Future`.
    temp5-productid = `HT-1036`.
    temp5-suppliername = `Very Best Screens`.
    temp5-width = `45`.
    temp5-depth = `26`.
    temp5-height = `46`.
    temp5-dimunit = `cm`.
    temp5-weightmeasure = `15`.
    temp5-weightunit = `KG`.
    temp5-weight_state = `Error`.
    temp5-price = `430`.
    temp5-currencycode = `EUR`.
    INSERT temp5 INTO TABLE temp4.
    temp5-name = `Flat XL`.
    temp5-productid = `HT-1037`.
    temp5-suppliername = `Very Best Screens`.
    temp5-width = `54.5`.
    temp5-depth = `22.1`.
    temp5-height = `39.1`.
    temp5-dimunit = `cm`.
    temp5-weightmeasure = `17`.
    temp5-weightunit = `KG`.
    temp5-weight_state = `Error`.
    temp5-price = `1230`.
    temp5-currencycode = `EUR`.
    INSERT temp5 INTO TABLE temp4.
    temp5-name = `Laser Professional Eco`.
    temp5-productid = `HT-1040`.
    temp5-suppliername = `Alpha Printers`.
    temp5-width = `51`.
    temp5-depth = `46`.
    temp5-height = `30`.
    temp5-dimunit = `cm`.
    temp5-weightmeasure = `32`.
    temp5-weightunit = `KG`.
    temp5-weight_state = `Error`.
    temp5-price = `830`.
    temp5-currencycode = `EUR`.
    INSERT temp5 INTO TABLE temp4.
    temp5-name = `Laser Basic`.
    temp5-productid = `HT-1041`.
    temp5-suppliername = `Alpha Printers`.
    temp5-width = `48`.
    temp5-depth = `42`.
    temp5-height = `26`.
    temp5-dimunit = `cm`.
    temp5-weightmeasure = `23`.
    temp5-weightunit = `KG`.
    temp5-weight_state = `Error`.
    temp5-price = `490`.
    temp5-currencycode = `EUR`.
    INSERT temp5 INTO TABLE temp4.
    temp5-name = `Laser Allround`.
    temp5-productid = `HT-1042`.
    temp5-suppliername = `Alpha Printers`.
    temp5-width = `53`.
    temp5-depth = `50`.
    temp5-height = `65`.
    temp5-dimunit = `cm`.
    temp5-weightmeasure = `17`.
    temp5-weightunit = `KG`.
    temp5-weight_state = `Error`.
    temp5-price = `349`.
    temp5-currencycode = `EUR`.
    INSERT temp5 INTO TABLE temp4.
    temp5-name = `Ultra Jet Super Color`.
    temp5-productid = `HT-1050`.
    temp5-suppliername = `Alpha Printers`.
    temp5-width = `41`.
    temp5-depth = `41`.
    temp5-height = `28`.
    temp5-dimunit = `cm`.
    temp5-weightmeasure = `3`.
    temp5-weightunit = `KG`.
    temp5-weight_state = `Warning`.
    temp5-price = `139`.
    temp5-currencycode = `EUR`.
    INSERT temp5 INTO TABLE temp4.
    temp5-name = `Ultra Jet Mobile`.
    temp5-productid = `HT-1051`.
    temp5-suppliername = `Printer for All`.
    temp5-width = `46`.
    temp5-depth = `32`.
    temp5-height = `25`.
    temp5-dimunit = `cm`.
    temp5-weightmeasure = `1.9`.
    temp5-weightunit = `KG`.
    temp5-weight_state = `Warning`.
    temp5-price = `99`.
    temp5-currencycode = `EUR`.
    INSERT temp5 INTO TABLE temp4.
    temp5-name = `Ultra Jet Super Highspeed`.
    temp5-productid = `HT-1052`.
    temp5-suppliername = `Printer for All`.
    temp5-width = `41`.
    temp5-depth = `41`.
    temp5-height = `28`.
    temp5-dimunit = `cm`.
    temp5-weightmeasure = `18`.
    temp5-weightunit = `KG`.
    temp5-weight_state = `Error`.
    temp5-price = `170`.
    temp5-currencycode = `EUR`.
    INSERT temp5 INTO TABLE temp4.
    temp5-name = `Multi Print`.
    temp5-productid = `HT-1055`.
    temp5-suppliername = `Printer for All`.
    temp5-width = `55`.
    temp5-depth = `45`.
    temp5-height = `29`.
    temp5-dimunit = `cm`.
    temp5-weightmeasure = `6.3`.
    temp5-weightunit = `KG`.
    temp5-weight_state = `Error`.
    temp5-price = `99`.
    temp5-currencycode = `EUR`.
    INSERT temp5 INTO TABLE temp4.
    temp5-name = `Multi Color`.
    temp5-productid = `HT-1056`.
    temp5-suppliername = `Printer for All`.
    temp5-width = `51`.
    temp5-depth = `41.3`.
    temp5-height = `22`.
    temp5-dimunit = `cm`.
    temp5-weightmeasure = `4.3`.
    temp5-weightunit = `KG`.
    temp5-weight_state = `Warning`.
    temp5-price = `119`.
    temp5-currencycode = `EUR`.
    INSERT temp5 INTO TABLE temp4.
    temp5-name = `Cordless Mouse`.
    temp5-productid = `HT-1060`.
    temp5-suppliername = `Oxynum`.
    temp5-width = `6`.
    temp5-depth = `14.5`.
    temp5-height = `3.5`.
    temp5-dimunit = `cm`.
    temp5-weightmeasure = `0.09`.
    temp5-weightunit = `KG`.
    temp5-weight_state = `Success`.
    temp5-price = `9`.
    temp5-currencycode = `EUR`.
    INSERT temp5 INTO TABLE temp4.
    temp5-name = `Speed Mouse`.
    temp5-productid = `HT-1061`.
    temp5-suppliername = `Oxynum`.
    temp5-width = `7`.
    temp5-depth = `15`.
    temp5-height = `3.1`.
    temp5-dimunit = `cm`.
    temp5-weightmeasure = `0.09`.
    temp5-weightunit = `KG`.
    temp5-weight_state = `Success`.
    temp5-price = `7`.
    temp5-currencycode = `EUR`.
    INSERT temp5 INTO TABLE temp4.
    temp5-name = `Track Mouse`.
    temp5-productid = `HT-1062`.
    temp5-suppliername = `Oxynum`.
    temp5-width = `3`.
    temp5-depth = `7`.
    temp5-height = `4`.
    temp5-dimunit = `cm`.
    temp5-weightmeasure = `0.03`.
    temp5-weightunit = `KG`.
    temp5-weight_state = `Success`.
    temp5-price = `11`.
    temp5-currencycode = `EUR`.
    INSERT temp5 INTO TABLE temp4.
    temp5-name = `Ergonomic Keyboard`.
    temp5-productid = `HT-1063`.
    temp5-suppliername = `Oxynum`.
    temp5-width = `50`.
    temp5-depth = `21`.
    temp5-height = `3.5`.
    temp5-dimunit = `cm`.
    temp5-weightmeasure = `2.1`.
    temp5-weightunit = `KG`.
    temp5-weight_state = `Warning`.
    temp5-price = `14`.
    temp5-currencycode = `EUR`.
    INSERT temp5 INTO TABLE temp4.
    temp5-name = `Internet Keyboard`.
    temp5-productid = `HT-1064`.
    temp5-suppliername = `Oxynum`.
    temp5-width = `52`.
    temp5-depth = `25`.
    temp5-height = `3`.
    temp5-dimunit = `cm`.
    temp5-weightmeasure = `1.8`.
    temp5-weightunit = `KG`.
    temp5-weight_state = `Warning`.
    temp5-price = `16`.
    temp5-currencycode = `EUR`.
    INSERT temp5 INTO TABLE temp4.
    temp5-name = `Media Keyboard`.
    temp5-productid = `HT-1065`.
    temp5-suppliername = `Oxynum`.
    temp5-width = `51.4`.
    temp5-depth = `23`.
    temp5-height = `4`.
    temp5-dimunit = `cm`.
    temp5-weightmeasure = `2.3`.
    temp5-weightunit = `KG`.
    temp5-weight_state = `Warning`.
    temp5-price = `26`.
    temp5-currencycode = `EUR`.
    INSERT temp5 INTO TABLE temp4.
    temp5-name = `Mousepad`.
    temp5-productid = `HT-1066`.
    temp5-suppliername = `Oxynum`.
    temp5-width = `15`.
    temp5-depth = `6`.
    temp5-height = `0.2`.
    temp5-dimunit = `cm`.
    temp5-weightmeasure = `80`.
    temp5-weightunit = `G`.
    temp5-weight_state = `Success`.
    temp5-price = `6.99`.
    temp5-currencycode = `EUR`.
    INSERT temp5 INTO TABLE temp4.
    temp5-name = `Ergo Mousepad`.
    temp5-productid = `HT-1067`.
    temp5-suppliername = `Oxynum`.
    temp5-width = `15`.
    temp5-depth = `6`.
    temp5-height = `0.2`.
    temp5-dimunit = `cm`.
    temp5-weightmeasure = `80`.
    temp5-weightunit = `G`.
    temp5-weight_state = `Success`.
    temp5-price = `8.99`.
    temp5-currencycode = `EUR`.
    INSERT temp5 INTO TABLE temp4.
    temp5-name = `Designer Mousepad`.
    temp5-productid = `HT-1068`.
    temp5-suppliername = `Fasttech`.
    temp5-width = `24`.
    temp5-depth = `24`.
    temp5-height = `0.6`.
    temp5-dimunit = `cm`.
    temp5-weightmeasure = `90`.
    temp5-weightunit = `G`.
    temp5-weight_state = `Success`.
    temp5-price = `12.99`.
    temp5-currencycode = `EUR`.
    INSERT temp5 INTO TABLE temp4.
    temp5-name = `Universal card reader`.
    temp5-productid = `HT-1069`.
    temp5-suppliername = `Fasttech`.
    temp5-width = `6`.
    temp5-depth = `6`.
    temp5-height = `3`.
    temp5-dimunit = `cm`.
    temp5-weightmeasure = `45`.
    temp5-weightunit = `G`.
    temp5-weight_state = `Success`.
    temp5-price = `14`.
    temp5-currencycode = `EUR`.
    INSERT temp5 INTO TABLE temp4.
    temp5-name = `Proctra X`.
    temp5-productid = `HT-1070`.
    temp5-suppliername = `Ultrasonic United`.
    temp5-width = `22`.
    temp5-depth = `35`.
    temp5-height = `17`.
    temp5-dimunit = `cm`.
    temp5-weightmeasure = `0.255`.
    temp5-weightunit = `KG`.
    temp5-weight_state = `Success`.
    temp5-price = `70.9`.
    temp5-currencycode = `EUR`.
    INSERT temp5 INTO TABLE temp4.
    temp5-name = `Gladiator MX`.
    temp5-productid = `HT-1071`.
    temp5-suppliername = `Ultrasonic United`.
    temp5-width = `22`.
    temp5-depth = `35`.
    temp5-height = `17`.
    temp5-dimunit = `cm`.
    temp5-weightmeasure = `0.3`.
    temp5-weightunit = `KG`.
    temp5-weight_state = `Success`.
    temp5-price = `81.7`.
    temp5-currencycode = `EUR`.
    INSERT temp5 INTO TABLE temp4.
    temp5-name = `Hurricane GX`.
    temp5-productid = `HT-1072`.
    temp5-suppliername = `Ultrasonic United`.
    temp5-width = `22`.
    temp5-depth = `35`.
    temp5-height = `17`.
    temp5-dimunit = `cm`.
    temp5-weightmeasure = `0.4`.
    temp5-weightunit = `KG`.
    temp5-weight_state = `Success`.
    temp5-price = `101.2`.
    temp5-currencycode = `EUR`.
    INSERT temp5 INTO TABLE temp4.
    temp5-name = `Hurricane GX/LN`.
    temp5-productid = `HT-1073`.
    temp5-suppliername = `Smartcards`.
    temp5-width = `22`.
    temp5-depth = `35`.
    temp5-height = `17`.
    temp5-dimunit = `cm`.
    temp5-weightmeasure = `0.4`.
    temp5-weightunit = `KG`.
    temp5-weight_state = `Success`.
    temp5-price = `139.99`.
    temp5-currencycode = `EUR`.
    INSERT temp5 INTO TABLE temp4.
    temp5-name = `Photo Scan`.
    temp5-productid = `HT-1080`.
    temp5-suppliername = `Printer for All`.
    temp5-width = `34`.
    temp5-depth = `48`.
    temp5-height = `5`.
    temp5-dimunit = `cm`.
    temp5-weightmeasure = `2.3`.
    temp5-weightunit = `KG`.
    temp5-weight_state = `Warning`.
    temp5-price = `129`.
    temp5-currencycode = `EUR`.
    INSERT temp5 INTO TABLE temp4.
    temp5-name = `Power Scan`.
    temp5-productid = `HT-1081`.
    temp5-suppliername = `Printer for All`.
    temp5-width = `31`.
    temp5-depth = `43`.
    temp5-height = `7`.
    temp5-dimunit = `cm`.
    temp5-weightmeasure = `2.4`.
    temp5-weightunit = `KG`.
    temp5-weight_state = `Warning`.
    temp5-price = `89`.
    temp5-currencycode = `EUR`.
    INSERT temp5 INTO TABLE temp4.
    temp5-name = `Jet Scan Professional`.
    temp5-productid = `HT-1082`.
    temp5-suppliername = `Printer for All`.
    temp5-width = `33`.
    temp5-depth = `41`.
    temp5-height = `12`.
    temp5-dimunit = `cm`.
    temp5-weightmeasure = `3.2`.
    temp5-weightunit = `KG`.
    temp5-weight_state = `Warning`.
    temp5-price = `169`.
    temp5-currencycode = `EUR`.
    INSERT temp5 INTO TABLE temp4.
    temp5-name = `Jet Scan Professional`.
    temp5-productid = `HT-1083`.
    temp5-suppliername = `Printer for All`.
    temp5-width = `35`.
    temp5-depth = `40`.
    temp5-height = `10`.
    temp5-dimunit = `cm`.
    temp5-weightmeasure = `3.2`.
    temp5-weightunit = `KG`.
    temp5-weight_state = `Warning`.
    temp5-price = `189`.
    temp5-currencycode = `EUR`.
    INSERT temp5 INTO TABLE temp4.
    temp5-name = `Copymaster`.
    temp5-productid = `HT-1085`.
    temp5-suppliername = `Alpha Printers`.
    temp5-width = `45`.
    temp5-depth = `42`.
    temp5-height = `22`.
    temp5-dimunit = `cm`.
    temp5-weightmeasure = `23.2`.
    temp5-weightunit = `KG`.
    temp5-weight_state = `Error`.
    temp5-price = `1499`.
    temp5-currencycode = `EUR`.
    INSERT temp5 INTO TABLE temp4.
    temp5-name = `Surround Sound`.
    temp5-productid = `HT-1090`.
    temp5-suppliername = `Speaker Experts`.
    temp5-width = `12`.
    temp5-depth = `10`.
    temp5-height = `16`.
    temp5-dimunit = `cm`.
    temp5-weightmeasure = `3`.
    temp5-weightunit = `KG`.
    temp5-weight_state = `Warning`.
    temp5-price = `39`.
    temp5-currencycode = `EUR`.
    INSERT temp5 INTO TABLE temp4.
    temp5-name = `Blaster Extreme`.
    temp5-productid = `HT-1091`.
    temp5-suppliername = `Speaker Experts`.
    temp5-width = `13`.
    temp5-depth = `11`.
    temp5-height = `17.5`.
    temp5-dimunit = `cm`.
    temp5-weightmeasure = `1.4`.
    temp5-weightunit = `KG`.
    temp5-weight_state = `Warning`.
    temp5-price = `26`.
    temp5-currencycode = `EUR`.
    INSERT temp5 INTO TABLE temp4.
    temp5-name = `Sound Booster`.
    temp5-productid = `HT-1092`.
    temp5-suppliername = `Speaker Experts`.
    temp5-width = `12.4`.
    temp5-depth = `10.4`.
    temp5-height = `18.1`.
    temp5-dimunit = `cm`.
    temp5-weightmeasure = `2.1`.
    temp5-weightunit = `KG`.
    temp5-weight_state = `Warning`.
    temp5-price = `45`.
    temp5-currencycode = `EUR`.
    INSERT temp5 INTO TABLE temp4.
    temp5-name = `Lovely Sound 5.1 Wireless`.
    temp5-productid = `HT-1095`.
    temp5-suppliername = `Fasttech`.
    temp5-width = `24`.
    temp5-depth = `19`.
    temp5-height = `23`.
    temp5-dimunit = `cm`.
    temp5-weightmeasure = `80`.
    temp5-weightunit = `G`.
    temp5-weight_state = `Success`.
    temp5-price = `49`.
    temp5-currencycode = `EUR`.
    INSERT temp5 INTO TABLE temp4.
    temp5-name = `Lovely Sound 5.1`.
    temp5-productid = `HT-1096`.
    temp5-suppliername = `Fasttech`.
    temp5-width = `25`.
    temp5-depth = `17`.
    temp5-height = `19`.
    temp5-dimunit = `cm`.
    temp5-weightmeasure = `130`.
    temp5-weightunit = `G`.
    temp5-weight_state = `Success`.
    temp5-price = `39`.
    temp5-currencycode = `EUR`.
    INSERT temp5 INTO TABLE temp4.
    temp5-name = `Lovely Sound Stereo`.
    temp5-productid = `HT-1097`.
    temp5-suppliername = `Fasttech`.
    temp5-width = `21.3`.
    temp5-depth = `2.4`.
    temp5-height = `19.7`.
    temp5-dimunit = `cm`.
    temp5-weightmeasure = `60`.
    temp5-weightunit = `G`.
    temp5-weight_state = `Success`.
    temp5-price = `29`.
    temp5-currencycode = `EUR`.
    INSERT temp5 INTO TABLE temp4.
    temp5-name = `Smart Office`.
    temp5-productid = `HT-1100`.
    temp5-suppliername = `Technocom`.
    temp5-width = `15`.
    temp5-depth = `6.5`.
    temp5-height = `2.1`.
    temp5-dimunit = `cm`.
    temp5-weightmeasure = `1.2`.
    temp5-weightunit = `KG`.
    temp5-weight_state = `Warning`.
    temp5-price = `89.9`.
    temp5-currencycode = `EUR`.
    INSERT temp5 INTO TABLE temp4.
    temp5-name = `Smart Design`.
    temp5-productid = `HT-1101`.
    temp5-suppliername = `Technocom`.
    temp5-width = `14`.
    temp5-depth = `6.7`.
    temp5-height = `24`.
    temp5-dimunit = `cm`.
    temp5-weightmeasure = `0.8`.
    temp5-weightunit = `KG`.
    temp5-weight_state = `Success`.
    temp5-price = `79.9`.
    temp5-currencycode = `EUR`.
    INSERT temp5 INTO TABLE temp4.
    temp5-name = `Smart Network`.
    temp5-productid = `HT-1102`.
    temp5-suppliername = `Technocom`.
    temp5-width = `16`.
    temp5-depth = `6`.
    temp5-height = `27`.
    temp5-dimunit = `cm`.
    temp5-weightmeasure = `0.8`.
    temp5-weightunit = `KG`.
    temp5-weight_state = `Success`.
    temp5-price = `69`.
    temp5-currencycode = `EUR`.
    INSERT temp5 INTO TABLE temp4.
    temp5-name = `Smart Multimedia`.
    temp5-productid = `HT-1103`.
    temp5-suppliername = `Technocom`.
    temp5-width = `11`.
    temp5-depth = `3.4`.
    temp5-height = `22`.
    temp5-dimunit = `cm`.
    temp5-weightmeasure = `0.8`.
    temp5-weightunit = `KG`.
    temp5-weight_state = `Success`.
    temp5-price = `77`.
    temp5-currencycode = `EUR`.
    INSERT temp5 INTO TABLE temp4.
    temp5-name = `Smart Games`.
    temp5-productid = `HT-1104`.
    temp5-suppliername = `Technocom`.
    temp5-width = `10`.
    temp5-depth = `3`.
    temp5-height = `30`.
    temp5-dimunit = `cm`.
    temp5-weightmeasure = `1.1`.
    temp5-weightunit = `KG`.
    temp5-weight_state = `Warning`.
    temp5-price = `55`.
    temp5-currencycode = `EUR`.
    INSERT temp5 INTO TABLE temp4.
    temp5-name = `Smart Internet Antivirus`.
    temp5-productid = `HT-1105`.
    temp5-suppliername = `Brainsoft`.
    temp5-width = `16`.
    temp5-depth = `4`.
    temp5-height = `21`.
    temp5-dimunit = `cm`.
    temp5-weightmeasure = `0.7`.
    temp5-weightunit = `KG`.
    temp5-weight_state = `Success`.
    temp5-price = `29`.
    temp5-currencycode = `EUR`.
    INSERT temp5 INTO TABLE temp4.
    temp5-name = `Smart Firewall`.
    temp5-productid = `HT-1106`.
    temp5-suppliername = `Brainsoft`.
    temp5-width = `17.9`.
    temp5-depth = `4.2`.
    temp5-height = `23.1`.
    temp5-dimunit = `cm`.
    temp5-weightmeasure = `0.9`.
    temp5-weightunit = `KG`.
    temp5-weight_state = `Success`.
    temp5-price = `34`.
    temp5-currencycode = `EUR`.
    INSERT temp5 INTO TABLE temp4.
    temp5-name = `Smart Money`.
    temp5-productid = `HT-1107`.
    temp5-suppliername = `Brainsoft`.
    temp5-width = `12`.
    temp5-depth = `1.5`.
    temp5-height = `19`.
    temp5-dimunit = `cm`.
    temp5-weightmeasure = `0.5`.
    temp5-weightunit = `KG`.
    temp5-weight_state = `Success`.
    temp5-price = `29.9`.
    temp5-currencycode = `EUR`.
    INSERT temp5 INTO TABLE temp4.
    temp5-name = `PC Lock`.
    temp5-productid = `HT-1110`.
    temp5-suppliername = `Red Point Stores`.
    temp5-width = `20`.
    temp5-depth = `8`.
    temp5-height = `4.3`.
    temp5-dimunit = `cm`.
    temp5-weightmeasure = `0.03`.
    temp5-weightunit = `KG`.
    temp5-weight_state = `Success`.
    temp5-price = `8.9`.
    temp5-currencycode = `EUR`.
    INSERT temp5 INTO TABLE temp4.
    temp5-name = `Notebook Lock`.
    temp5-productid = `HT-1111`.
    temp5-suppliername = `Red Point Stores`.
    temp5-width = `31`.
    temp5-depth = `9`.
    temp5-height = `7`.
    temp5-dimunit = `cm`.
    temp5-weightmeasure = `0.02`.
    temp5-weightunit = `KG`.
    temp5-weight_state = `Success`.
    temp5-price = `6.9`.
    temp5-currencycode = `EUR`.
    INSERT temp5 INTO TABLE temp4.
    temp5-name = `Web cam reality`.
    temp5-productid = `HT-1112`.
    temp5-suppliername = `Red Point Stores`.
    temp5-width = `9`.
    temp5-depth = `8.2`.
    temp5-height = `1.3`.
    temp5-dimunit = `cm`.
    temp5-weightmeasure = `0.075`.
    temp5-weightunit = `KG`.
    temp5-weight_state = `Success`.
    temp5-price = `39`.
    temp5-currencycode = `EUR`.
    INSERT temp5 INTO TABLE temp4.
    temp5-name = `Screen clean`.
    temp5-productid = `HT-1113`.
    temp5-suppliername = `Red Point Stores`.
    temp5-width = `2`.
    temp5-depth = `2`.
    temp5-height = `0.1`.
    temp5-dimunit = `cm`.
    temp5-weightmeasure = `0.05`.
    temp5-weightunit = `KG`.
    temp5-weight_state = `Success`.
    temp5-price = `2.3`.
    temp5-currencycode = `EUR`.
    INSERT temp5 INTO TABLE temp4.
    temp5-name = `Fabric bag professional`.
    temp5-productid = `HT-1114`.
    temp5-suppliername = `Red Point Stores`.
    temp5-width = `42`.
    temp5-depth = `32`.
    temp5-height = `7`.
    temp5-dimunit = `cm`.
    temp5-weightmeasure = `1.8`.
    temp5-weightunit = `KG`.
    temp5-weight_state = `Warning`.
    temp5-price = `31`.
    temp5-currencycode = `EUR`.
    INSERT temp5 INTO TABLE temp4.
    temp5-name = `Wireless DSL Router`.
    temp5-productid = `HT-1115`.
    temp5-suppliername = `Red Point Stores`.
    temp5-width = `19.3`.
    temp5-depth = `18`.
    temp5-height = `5`.
    temp5-dimunit = `cm`.
    temp5-weightmeasure = `0.45`.
    temp5-weightunit = `KG`.
    temp5-weight_state = `Success`.
    temp5-price = `49`.
    temp5-currencycode = `EUR`.
    INSERT temp5 INTO TABLE temp4.
    temp5-name = `Wireless DSL Router / Repeater`.
    temp5-productid = `HT-1116`.
    temp5-suppliername = `Red Point Stores`.
    temp5-width = `19.3`.
    temp5-depth = `18`.
    temp5-height = `5`.
    temp5-dimunit = `cm`.
    temp5-weightmeasure = `0.45`.
    temp5-weightunit = `KG`.
    temp5-weight_state = `Success`.
    temp5-price = `59`.
    temp5-currencycode = `EUR`.
    INSERT temp5 INTO TABLE temp4.
    temp5-name = `Wireless DSL Router / Repeater and Print Server`.
    temp5-productid = `HT-1117`.
    temp5-suppliername = `Technocom`.
    temp5-width = `19.3`.
    temp5-depth = `18`.
    temp5-height = `5`.
    temp5-dimunit = `cm`.
    temp5-weightmeasure = `0.45`.
    temp5-weightunit = `KG`.
    temp5-weight_state = `Success`.
    temp5-price = `69`.
    temp5-currencycode = `EUR`.
    INSERT temp5 INTO TABLE temp4.
    temp5-name = `USB Stick`.
    temp5-productid = `HT-1118`.
    temp5-suppliername = `Technocom`.
    temp5-width = `1.5`.
    temp5-depth = `8.7`.
    temp5-height = `1.2`.
    temp5-dimunit = `cm`.
    temp5-weightmeasure = `0.015`.
    temp5-weightunit = `KG`.
    temp5-weight_state = `Success`.
    temp5-price = `35`.
    temp5-currencycode = `EUR`.
    INSERT temp5 INTO TABLE temp4.
    temp5-name = `Travel Adapter`.
    temp5-productid = `HT-1119`.
    temp5-suppliername = `Titanium`.
    temp5-width = `2`.
    temp5-depth = `3.1`.
    temp5-height = `3.9`.
    temp5-dimunit = `cm`.
    temp5-weightmeasure = `88`.
    temp5-weightunit = `G`.
    temp5-weight_state = `Success`.
    temp5-price = `79`.
    temp5-currencycode = `EUR`.
    INSERT temp5 INTO TABLE temp4.
    temp5-name = `Cordless Bluetooth Keyboard, english international`.
    temp5-productid = `HT-1120`.
    temp5-suppliername = `Technocom`.
    temp5-width = `51.4`.
    temp5-depth = `23`.
    temp5-height = `4`.
    temp5-dimunit = `cm`.
    temp5-weightmeasure = `1`.
    temp5-weightunit = `KG`.
    temp5-weight_state = `Warning`.
    temp5-price = `29`.
    temp5-currencycode = `EUR`.
    INSERT temp5 INTO TABLE temp4.
    temp5-name = `Flat XXL`.
    temp5-productid = `HT-1137`.
    temp5-suppliername = `Technocom`.
    temp5-width = `54`.
    temp5-depth = `22`.
    temp5-height = `38`.
    temp5-dimunit = `cm`.
    temp5-weightmeasure = `18`.
    temp5-weightunit = `KG`.
    temp5-weight_state = `Error`.
    temp5-price = `1430`.
    temp5-currencycode = `EUR`.
    INSERT temp5 INTO TABLE temp4.
    temp5-name = `Pocket Mouse`.
    temp5-productid = `HT-1138`.
    temp5-suppliername = `Technocom`.
    temp5-width = `0.3`.
    temp5-depth = `0.5`.
    temp5-height = `1`.
    temp5-dimunit = `cm`.
    temp5-weightmeasure = `0.02`.
    temp5-weightunit = `KG`.
    temp5-weight_state = `Success`.
    temp5-price = `23`.
    temp5-currencycode = `EUR`.
    INSERT temp5 INTO TABLE temp4.
    temp5-name = `PC Power Station`.
    temp5-productid = `HT-1210`.
    temp5-suppliername = `Technocom`.
    temp5-width = `28`.
    temp5-depth = `31`.
    temp5-height = `43`.
    temp5-dimunit = `cm`.
    temp5-weightmeasure = `2.3`.
    temp5-weightunit = `KG`.
    temp5-weight_state = `Warning`.
    temp5-price = `2399`.
    temp5-currencycode = `EUR`.
    INSERT temp5 INTO TABLE temp4.
    temp5-name = `Astro Laptop 1516`.
    temp5-productid = `HT-1251`.
    temp5-suppliername = `Ultrasonic United`.
    temp5-width = `30`.
    temp5-depth = `18`.
    temp5-height = `3`.
    temp5-dimunit = `cm`.
    temp5-weightmeasure = `4.2`.
    temp5-weightunit = `KG`.
    temp5-weight_state = `Warning`.
    temp5-price = `989`.
    temp5-currencycode = `EUR`.
    INSERT temp5 INTO TABLE temp4.
    temp5-name = `Astro Phone 6`.
    temp5-productid = `HT-1252`.
    temp5-suppliername = `Ultrasonic United`.
    temp5-width = `8`.
    temp5-depth = `6`.
    temp5-height = `1.5`.
    temp5-dimunit = `cm`.
    temp5-weightmeasure = `0.75`.
    temp5-weightunit = `KG`.
    temp5-weight_state = `Success`.
    temp5-price = `649`.
    temp5-currencycode = `EUR`.
    INSERT temp5 INTO TABLE temp4.
    temp5-name = `Benda Laptop 1408`.
    temp5-productid = `HT-1253`.
    temp5-suppliername = `Ultrasonic United`.
    temp5-width = `30`.
    temp5-depth = `18`.
    temp5-height = `3`.
    temp5-dimunit = `cm`.
    temp5-weightmeasure = `4.2`.
    temp5-weightunit = `KG`.
    temp5-weight_state = `Warning`.
    temp5-price = `976`.
    temp5-currencycode = `EUR`.
    INSERT temp5 INTO TABLE temp4.
    temp5-name = `Bending Screen 21HD`.
    temp5-productid = `HT-1254`.
    temp5-suppliername = `Ultrasonic United`.
    temp5-width = `37`.
    temp5-depth = `12`.
    temp5-height = `36`.
    temp5-dimunit = `cm`.
    temp5-weightmeasure = `15`.
    temp5-weightunit = `KG`.
    temp5-weight_state = `Error`.
    temp5-price = `250`.
    temp5-currencycode = `EUR`.
    INSERT temp5 INTO TABLE temp4.
    temp5-name = `Broad Screen 22HD`.
    temp5-productid = `HT-1255`.
    temp5-suppliername = `Ultrasonic United`.
    temp5-width = `39`.
    temp5-depth = `12`.
    temp5-height = `38`.
    temp5-dimunit = `cm`.
    temp5-weightmeasure = `16`.
    temp5-weightunit = `KG`.
    temp5-weight_state = `Error`.
    temp5-price = `270`.
    temp5-currencycode = `EUR`.
    INSERT temp5 INTO TABLE temp4.
    temp5-name = `Cerdik Phone 7`.
    temp5-productid = `HT-1256`.
    temp5-suppliername = `Ultrasonic United`.
    temp5-width = `9`.
    temp5-depth = `15`.
    temp5-height = `1.5`.
    temp5-dimunit = `cm`.
    temp5-weightmeasure = `0.75`.
    temp5-weightunit = `KG`.
    temp5-weight_state = `Success`.
    temp5-price = `549`.
    temp5-currencycode = `EUR`.
    INSERT temp5 INTO TABLE temp4.
    temp5-name = `Cepat Tablet 10.5`.
    temp5-productid = `HT-1257`.
    temp5-suppliername = `Ultrasonic United`.
    temp5-width = `48`.
    temp5-depth = `31`.
    temp5-height = `4.5`.
    temp5-dimunit = `cm`.
    temp5-weightmeasure = `2.8`.
    temp5-weightunit = `KG`.
    temp5-weight_state = `Warning`.
    temp5-price = `549`.
    temp5-currencycode = `EUR`.
    INSERT temp5 INTO TABLE temp4.
    temp5-name = `Cepat Tablet 8`.
    temp5-productid = `HT-1258`.
    temp5-suppliername = `Ultrasonic United`.
    temp5-width = `38`.
    temp5-depth = `21`.
    temp5-height = `3.5`.
    temp5-dimunit = `cm`.
    temp5-weightmeasure = `2.5`.
    temp5-weightunit = `KG`.
    temp5-weight_state = `Warning`.
    temp5-price = `529`.
    temp5-currencycode = `EUR`.
    INSERT temp5 INTO TABLE temp4.
    temp5-name = `Server Basic`.
    temp5-productid = `HT-1500`.
    temp5-suppliername = `Technocom`.
    temp5-width = `34`.
    temp5-depth = `35`.
    temp5-height = `23`.
    temp5-dimunit = `cm`.
    temp5-weightmeasure = `18`.
    temp5-weightunit = `KG`.
    temp5-weight_state = `Error`.
    temp5-price = `5000`.
    temp5-currencycode = `EUR`.
    INSERT temp5 INTO TABLE temp4.
    temp5-name = `Server Professional`.
    temp5-productid = `HT-1501`.
    temp5-suppliername = `Technocom`.
    temp5-width = `29`.
    temp5-depth = `30`.
    temp5-height = `27`.
    temp5-dimunit = `cm`.
    temp5-weightmeasure = `25`.
    temp5-weightunit = `KG`.
    temp5-weight_state = `Error`.
    temp5-price = `15000`.
    temp5-currencycode = `EUR`.
    INSERT temp5 INTO TABLE temp4.
    temp5-name = `Server Power Pro`.
    temp5-productid = `HT-1502`.
    temp5-suppliername = `Technocom`.
    temp5-width = `22`.
    temp5-depth = `27.3`.
    temp5-height = `37`.
    temp5-dimunit = `cm`.
    temp5-weightmeasure = `35`.
    temp5-weightunit = `KG`.
    temp5-weight_state = `Error`.
    temp5-price = `25000`.
    temp5-currencycode = `EUR`.
    INSERT temp5 INTO TABLE temp4.
    temp5-name = `Family PC Basic`.
    temp5-productid = `HT-1600`.
    temp5-suppliername = `Titanium`.
    temp5-width = `21.4`.
    temp5-depth = `29`.
    temp5-height = `38`.
    temp5-dimunit = `cm`.
    temp5-weightmeasure = `4.8`.
    temp5-weightunit = `KG`.
    temp5-weight_state = `Warning`.
    temp5-price = `600`.
    temp5-currencycode = `EUR`.
    INSERT temp5 INTO TABLE temp4.
    t_all = temp4.
    CLEAR temp6.
    temp6 = t_all.
    temp7-name = `Family PC Pro`.
    temp7-productid = `HT-1601`.
    temp7-suppliername = `Titanium`.
    temp7-width = `25`.
    temp7-depth = `31.7`.
    temp7-height = `40.2`.
    temp7-dimunit = `cm`.
    temp7-weightmeasure = `5.3`.
    temp7-weightunit = `KG`.
    temp7-weight_state = `Error`.
    temp7-price = `900`.
    temp7-currencycode = `EUR`.
    INSERT temp7 INTO TABLE temp6.
    temp7-name = `Gaming Monster`.
    temp7-productid = `HT-1602`.
    temp7-suppliername = `Titanium`.
    temp7-width = `26.5`.
    temp7-depth = `34`.
    temp7-height = `47`.
    temp7-dimunit = `cm`.
    temp7-weightmeasure = `5.9`.
    temp7-weightunit = `KG`.
    temp7-weight_state = `Error`.
    temp7-price = `1200`.
    temp7-currencycode = `EUR`.
    INSERT temp7 INTO TABLE temp6.
    temp7-name = `Gaming Monster Pro`.
    temp7-productid = `HT-1603`.
    temp7-suppliername = `Titanium`.
    temp7-width = `27`.
    temp7-depth = `28`.
    temp7-height = `42`.
    temp7-dimunit = `cm`.
    temp7-weightmeasure = `6.8`.
    temp7-weightunit = `KG`.
    temp7-weight_state = `Error`.
    temp7-price = `1700`.
    temp7-currencycode = `EUR`.
    INSERT temp7 INTO TABLE temp6.
    temp7-name = `7" Widescreen Portable DVD Player w MP3`.
    temp7-productid = `HT-2000`.
    temp7-suppliername = `Titanium`.
    temp7-width = `21.4`.
    temp7-depth = `19`.
    temp7-height = `27.6`.
    temp7-dimunit = `cm`.
    temp7-weightmeasure = `0.79`.
    temp7-weightunit = `KG`.
    temp7-weight_state = `Success`.
    temp7-price = `249.99`.
    temp7-currencycode = `EUR`.
    INSERT temp7 INTO TABLE temp6.
    temp7-name = `10" Portable DVD player`.
    temp7-productid = `HT-2001`.
    temp7-suppliername = `Titanium`.
    temp7-width = `24`.
    temp7-depth = `19.5`.
    temp7-height = `29`.
    temp7-dimunit = `cm`.
    temp7-weightmeasure = `0.84`.
    temp7-weightunit = `KG`.
    temp7-weight_state = `Success`.
    temp7-price = `449.99`.
    temp7-currencycode = `EUR`.
    INSERT temp7 INTO TABLE temp6.
    temp7-name = `Portable DVD Player with 9" LCD Monitor`.
    temp7-productid = `HT-2002`.
    temp7-suppliername = `Technocom`.
    temp7-width = `21`.
    temp7-depth = `16.5`.
    temp7-height = `14`.
    temp7-dimunit = `cm`.
    temp7-weightmeasure = `0.72`.
    temp7-weightunit = `KG`.
    temp7-weight_state = `Success`.
    temp7-price = `853.99`.
    temp7-currencycode = `EUR`.
    INSERT temp7 INTO TABLE temp6.
    temp7-name = `CD/DVD case: 264 sleeves`.
    temp7-productid = `HT-2025`.
    temp7-suppliername = `Titanium`.
    temp7-width = `13`.
    temp7-depth = `13`.
    temp7-height = `20`.
    temp7-dimunit = `cm`.
    temp7-weightmeasure = `0.65`.
    temp7-weightunit = `KG`.
    temp7-weight_state = `Success`.
    temp7-price = `44.99`.
    temp7-currencycode = `EUR`.
    INSERT temp7 INTO TABLE temp6.
    temp7-name = `Audio/Video Cable Kit - 4m`.
    temp7-productid = `HT-2026`.
    temp7-suppliername = `Titanium`.
    temp7-width = `21`.
    temp7-depth = `10.2`.
    temp7-height = `13`.
    temp7-dimunit = `cm`.
    temp7-weightmeasure = `0.2`.
    temp7-weightunit = `KG`.
    temp7-weight_state = `Success`.
    temp7-price = `29.99`.
    temp7-currencycode = `EUR`.
    INSERT temp7 INTO TABLE temp6.
    temp7-name = `Removable CD/DVD Laser Labels`.
    temp7-productid = `HT-2027`.
    temp7-suppliername = `Titanium`.
    temp7-width = `5.5`.
    temp7-depth = `2`.
    temp7-height = `2`.
    temp7-dimunit = `cm`.
    temp7-weightmeasure = `0.15`.
    temp7-weightunit = `KG`.
    temp7-weight_state = `Success`.
    temp7-price = `8.99`.
    temp7-currencycode = `EUR`.
    INSERT temp7 INTO TABLE temp6.
    temp7-name = `Beam Breaker B-1`.
    temp7-productid = `HT-6100`.
    temp7-suppliername = `Titanium`.
    temp7-width = `30.4`.
    temp7-depth = `23.1`.
    temp7-height = `23`.
    temp7-dimunit = `cm`.
    temp7-weightmeasure = `1.7`.
    temp7-weightunit = `KG`.
    temp7-weight_state = `Warning`.
    temp7-price = `469`.
    temp7-currencycode = `EUR`.
    INSERT temp7 INTO TABLE temp6.
    temp7-name = `Beam Breaker B-2`.
    temp7-productid = `HT-6101`.
    temp7-suppliername = `Technocom`.
    temp7-width = `30.4`.
    temp7-depth = `23.1`.
    temp7-height = `23`.
    temp7-dimunit = `cm`.
    temp7-weightmeasure = `2`.
    temp7-weightunit = `KG`.
    temp7-weight_state = `Warning`.
    temp7-price = `679`.
    temp7-currencycode = `EUR`.
    INSERT temp7 INTO TABLE temp6.
    temp7-name = `Beam Breaker B-3`.
    temp7-productid = `HT-6102`.
    temp7-suppliername = `Technocom`.
    temp7-width = `30.4`.
    temp7-depth = `23.1`.
    temp7-height = `23`.
    temp7-dimunit = `cm`.
    temp7-weightmeasure = `2.5`.
    temp7-weightunit = `KG`.
    temp7-weight_state = `Warning`.
    temp7-price = `889`.
    temp7-currencycode = `EUR`.
    INSERT temp7 INTO TABLE temp6.
    temp7-name = `Play Movie`.
    temp7-productid = `HT-6110`.
    temp7-suppliername = `Fasttech`.
    temp7-width = `37`.
    temp7-depth = `24`.
    temp7-height = `6`.
    temp7-dimunit = `cm`.
    temp7-weightmeasure = `2.4`.
    temp7-weightunit = `KG`.
    temp7-weight_state = `Warning`.
    temp7-price = `130`.
    temp7-currencycode = `EUR`.
    INSERT temp7 INTO TABLE temp6.
    temp7-name = `Record Movie`.
    temp7-productid = `HT-6111`.
    temp7-suppliername = `Fasttech`.
    temp7-width = `38`.
    temp7-depth = `26`.
    temp7-height = `6.2`.
    temp7-dimunit = `cm`.
    temp7-weightmeasure = `3.1`.
    temp7-weightunit = `KG`.
    temp7-weight_state = `Warning`.
    temp7-price = `288`.
    temp7-currencycode = `EUR`.
    INSERT temp7 INTO TABLE temp6.
    temp7-name = `ITelo MusicStick`.
    temp7-productid = `HT-6120`.
    temp7-suppliername = `Fasttech`.
    temp7-width = `1.5`.
    temp7-depth = `6`.
    temp7-height = `1`.
    temp7-dimunit = `cm`.
    temp7-weightmeasure = `134`.
    temp7-weightunit = `G`.
    temp7-weight_state = `Success`.
    temp7-price = `45`.
    temp7-currencycode = `EUR`.
    INSERT temp7 INTO TABLE temp6.
    temp7-name = `ITelo Jog-Mate`.
    temp7-productid = `HT-6121`.
    temp7-suppliername = `Fasttech`.
    temp7-width = `5.1`.
    temp7-depth = `8`.
    temp7-height = `9.2`.
    temp7-dimunit = `cm`.
    temp7-weightmeasure = `134`.
    temp7-weightunit = `G`.
    temp7-weight_state = `Success`.
    temp7-price = `63`.
    temp7-currencycode = `EUR`.
    INSERT temp7 INTO TABLE temp6.
    temp7-name = `Power Pro Player 40`.
    temp7-productid = `HT-6122`.
    temp7-suppliername = `Fasttech`.
    temp7-width = `5.1`.
    temp7-depth = `8`.
    temp7-height = `9.2`.
    temp7-dimunit = `cm`.
    temp7-weightmeasure = `266`.
    temp7-weightunit = `G`.
    temp7-weight_state = `Success`.
    temp7-price = `167`.
    temp7-currencycode = `EUR`.
    INSERT temp7 INTO TABLE temp6.
    temp7-name = `Power Pro Player 80`.
    temp7-productid = `HT-6123`.
    temp7-suppliername = `Fasttech`.
    temp7-width = `4`.
    temp7-depth = `6`.
    temp7-height = `0.8`.
    temp7-dimunit = `cm`.
    temp7-weightmeasure = `267`.
    temp7-weightunit = `G`.
    temp7-weight_state = `Success`.
    temp7-price = `299`.
    temp7-currencycode = `EUR`.
    INSERT temp7 INTO TABLE temp6.
    temp7-name = `Flat Watch HD32`.
    temp7-productid = `HT-6130`.
    temp7-suppliername = `Very Best Screens`.
    temp7-width = `78`.
    temp7-depth = `22.1`.
    temp7-height = `55`.
    temp7-dimunit = `cm`.
    temp7-weightmeasure = `2.6`.
    temp7-weightunit = `KG`.
    temp7-weight_state = `Warning`.
    temp7-price = `1459`.
    temp7-currencycode = `EUR`.
    INSERT temp7 INTO TABLE temp6.
    temp7-name = `Flat Watch HD37`.
    temp7-productid = `HT-6131`.
    temp7-suppliername = `Very Best Screens`.
    temp7-width = `99.1`.
    temp7-depth = `26`.
    temp7-height = `61`.
    temp7-dimunit = `cm`.
    temp7-weightmeasure = `2.2`.
    temp7-weightunit = `KG`.
    temp7-weight_state = `Warning`.
    temp7-price = `1199`.
    temp7-currencycode = `EUR`.
    INSERT temp7 INTO TABLE temp6.
    temp7-name = `Flat Watch HD41`.
    temp7-productid = `HT-6132`.
    temp7-suppliername = `Very Best Screens`.
    temp7-width = `128`.
    temp7-depth = `23`.
    temp7-height = `79.1`.
    temp7-dimunit = `cm`.
    temp7-weightmeasure = `1.8`.
    temp7-weightunit = `KG`.
    temp7-weight_state = `Warning`.
    temp7-price = `899`.
    temp7-currencycode = `EUR`.
    INSERT temp7 INTO TABLE temp6.
    temp7-name = `Copperberry`.
    temp7-productid = `HT-7000`.
    temp7-suppliername = `Fasttech`.
    temp7-width = `8.1`.
    temp7-depth = `13`.
    temp7-height = `12.1`.
    temp7-dimunit = `cm`.
    temp7-weightmeasure = `0.5`.
    temp7-weightunit = `KG`.
    temp7-weight_state = `Success`.
    temp7-price = `549`.
    temp7-currencycode = `EUR`.
    INSERT temp7 INTO TABLE temp6.
    temp7-name = `Silverberry`.
    temp7-productid = `HT-7010`.
    temp7-suppliername = `Fasttech`.
    temp7-width = `8.1`.
    temp7-depth = `13`.
    temp7-height = `12.1`.
    temp7-dimunit = `cm`.
    temp7-weightmeasure = `0.5`.
    temp7-weightunit = `KG`.
    temp7-weight_state = `Success`.
    temp7-price = `549`.
    temp7-currencycode = `EUR`.
    INSERT temp7 INTO TABLE temp6.
    temp7-name = `Goldberry`.
    temp7-productid = `HT-7020`.
    temp7-suppliername = `Fasttech`.
    temp7-width = `8.1`.
    temp7-depth = `13`.
    temp7-height = `12.1`.
    temp7-dimunit = `cm`.
    temp7-weightmeasure = `0.5`.
    temp7-weightunit = `KG`.
    temp7-weight_state = `Success`.
    temp7-price = `549`.
    temp7-currencycode = `EUR`.
    INSERT temp7 INTO TABLE temp6.
    temp7-name = `Platinberry`.
    temp7-productid = `HT-7030`.
    temp7-suppliername = `Fasttech`.
    temp7-width = `8.1`.
    temp7-depth = `13`.
    temp7-height = `12.1`.
    temp7-dimunit = `cm`.
    temp7-weightmeasure = `0.5`.
    temp7-weightunit = `KG`.
    temp7-weight_state = `Success`.
    temp7-price = `549`.
    temp7-currencycode = `EUR`.
    INSERT temp7 INTO TABLE temp6.
    temp7-name = `ITelO FlexTop I4000`.
    temp7-productid = `HT-8000`.
    temp7-suppliername = `Titanium`.
    temp7-width = `31`.
    temp7-depth = `19`.
    temp7-height = `3.1`.
    temp7-dimunit = `cm`.
    temp7-weightmeasure = `4`.
    temp7-weightunit = `KG`.
    temp7-weight_state = `Warning`.
    temp7-price = `799`.
    temp7-currencycode = `EUR`.
    INSERT temp7 INTO TABLE temp6.
    temp7-name = `ITelO FlexTop I6300c`.
    temp7-productid = `HT-8001`.
    temp7-suppliername = `Titanium`.
    temp7-width = `32`.
    temp7-depth = `20`.
    temp7-height = `3.4`.
    temp7-dimunit = `cm`.
    temp7-weightmeasure = `4.2`.
    temp7-weightunit = `KG`.
    temp7-weight_state = `Warning`.
    temp7-price = `799`.
    temp7-currencycode = `EUR`.
    INSERT temp7 INTO TABLE temp6.
    temp7-name = `ITelO FlexTop I9100`.
    temp7-productid = `HT-8002`.
    temp7-suppliername = `Titanium`.
    temp7-width = `38`.
    temp7-depth = `21`.
    temp7-height = `4.1`.
    temp7-dimunit = `cm`.
    temp7-weightmeasure = `3.5`.
    temp7-weightunit = `KG`.
    temp7-weight_state = `Warning`.
    temp7-price = `1199`.
    temp7-currencycode = `EUR`.
    INSERT temp7 INTO TABLE temp6.
    temp7-name = `ITelO FlexTop I9800`.
    temp7-productid = `HT-8003`.
    temp7-suppliername = `Titanium`.
    temp7-width = `48`.
    temp7-depth = `31`.
    temp7-height = `4.5`.
    temp7-dimunit = `cm`.
    temp7-weightmeasure = `3.8`.
    temp7-weightunit = `KG`.
    temp7-weight_state = `Warning`.
    temp7-price = `1388`.
    temp7-currencycode = `EUR`.
    INSERT temp7 INTO TABLE temp6.
    temp7-name = `Smartphone Leather Case`.
    temp7-productid = `HT-9991`.
    temp7-suppliername = `Ultrasonic United`.
    temp7-width = `48`.
    temp7-depth = `31`.
    temp7-height = `4.5`.
    temp7-dimunit = `cm`.
    temp7-weightmeasure = `0.02`.
    temp7-weightunit = `KG`.
    temp7-weight_state = `Success`.
    temp7-price = `25`.
    temp7-currencycode = `EUR`.
    INSERT temp7 INTO TABLE temp6.
    temp7-name = `Smartphone Alpha`.
    temp7-productid = `HT-9992`.
    temp7-suppliername = `Ultrasonic United`.
    temp7-width = `48`.
    temp7-depth = `31`.
    temp7-height = `4.5`.
    temp7-dimunit = `cm`.
    temp7-weightmeasure = `0.75`.
    temp7-weightunit = `KG`.
    temp7-weight_state = `Success`.
    temp7-price = `599`.
    temp7-currencycode = `EUR`.
    INSERT temp7 INTO TABLE temp6.
    temp7-name = `Mini Tablet`.
    temp7-productid = `HT-9993`.
    temp7-suppliername = `Ultrasonic United`.
    temp7-width = `48`.
    temp7-depth = `31`.
    temp7-height = `4.5`.
    temp7-dimunit = `cm`.
    temp7-weightmeasure = `3.8`.
    temp7-weightunit = `KG`.
    temp7-weight_state = `Warning`.
    temp7-price = `833`.
    temp7-currencycode = `EUR`.
    INSERT temp7 INTO TABLE temp6.
    temp7-name = `Camcorder View`.
    temp7-productid = `HT-9994`.
    temp7-suppliername = `Ultrasonic United`.
    temp7-width = `48`.
    temp7-depth = `31`.
    temp7-height = `27`.
    temp7-dimunit = `cm`.
    temp7-weightmeasure = `3.8`.
    temp7-weightunit = `KG`.
    temp7-weight_state = `Warning`.
    temp7-price = `1388`.
    temp7-currencycode = `EUR`.
    INSERT temp7 INTO TABLE temp6.
    temp7-name = `Tablet Pouch`.
    temp7-productid = `HT-9995`.
    temp7-suppliername = `Titanium`.
    temp7-width = `25`.
    temp7-depth = `40`.
    temp7-height = `4.5`.
    temp7-dimunit = `cm`.
    temp7-weightmeasure = `0.03`.
    temp7-weightunit = `KG`.
    temp7-weight_state = `Success`.
    temp7-price = `20`.
    temp7-currencycode = `EUR`.
    INSERT temp7 INTO TABLE temp6.
    temp7-name = `Tablet Pouch`.
    temp7-productid = `HT-9996`.
    temp7-suppliername = `Titanium`.
    temp7-width = `25`.
    temp7-depth = `40`.
    temp7-height = `4.5`.
    temp7-dimunit = `cm`.
    temp7-weightmeasure = `0.03`.
    temp7-weightunit = `KG`.
    temp7-weight_state = `Success`.
    temp7-price = `20`.
    temp7-currencycode = `EUR`.
    INSERT temp7 INTO TABLE temp6.
    temp7-name = `e-Book Reader ReadMe`.
    temp7-productid = `HT-9997`.
    temp7-suppliername = `Titanium`.
    temp7-width = `48`.
    temp7-depth = `31`.
    temp7-height = `4.5`.
    temp7-dimunit = `cm`.
    temp7-weightmeasure = `3.8`.
    temp7-weightunit = `KG`.
    temp7-weight_state = `Warning`.
    temp7-price = `33`.
    temp7-currencycode = `EUR`.
    INSERT temp7 INTO TABLE temp6.
    temp7-name = `Smartphone Beta`.
    temp7-productid = `HT-9998`.
    temp7-suppliername = `Titanium`.
    temp7-width = `48`.
    temp7-depth = `31`.
    temp7-height = `4.5`.
    temp7-dimunit = `cm`.
    temp7-weightmeasure = `0.75`.
    temp7-weightunit = `KG`.
    temp7-weight_state = `Success`.
    temp7-price = `30`.
    temp7-currencycode = `EUR`.
    INSERT temp7 INTO TABLE temp6.
    temp7-name = `Maxi Tablet`.
    temp7-productid = `HT-9999`.
    temp7-suppliername = `Titanium`.
    temp7-width = `48`.
    temp7-depth = `31`.
    temp7-height = `4.5`.
    temp7-dimunit = `cm`.
    temp7-weightmeasure = `3.8`.
    temp7-weightunit = `KG`.
    temp7-weight_state = `Warning`.
    temp7-price = `749`.
    temp7-currencycode = `EUR`.
    INSERT temp7 INTO TABLE temp6.
    temp7-name = `Flyer`.
    temp7-productid = `PF-1000`.
    temp7-suppliername = `Titanium`.
    temp7-width = `46`.
    temp7-depth = `30`.
    temp7-height = `3`.
    temp7-dimunit = `cm`.
    temp7-weightmeasure = `0.01`.
    temp7-weightunit = `KG`.
    temp7-weight_state = `Success`.
    temp7-price = `0`.
    temp7-currencycode = `EUR`.
    INSERT temp7 INTO TABLE temp6.
    t_all = temp6.

    " the rows binding's sorter, applied to the data the backend sends
    SORT t_all BY name AS TEXT ASCENDING.
    t_products = t_all.

  ENDMETHOD.

ENDCLASS.
