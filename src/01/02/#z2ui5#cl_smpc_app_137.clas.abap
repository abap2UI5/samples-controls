" @keywords table sap.ui.table multi-level column headers overflowtoolbar title label text input
" @summary Example for multi-header of table
" @origin sap.ui.table.sample.MultiHeader - https://sdk.openui5.org/entity/sap.ui.table.Table/sample/sap.ui.table.sample.MultiHeader (evidence: live 2026-11-15 - part of a collective run)
CLASS /z2ui5/cl_smpc_app_137 DEFINITION PUBLIC.

  PUBLIC SECTION.
    INTERFACES /z2ui5/if_app.

    TYPES:
      BEGIN OF ty_row,
        supplier   TYPE string,
        street     TYPE string,
        city       TYPE string,
        phone      TYPE string,
        openorders TYPE i,
      END OF ty_row.
    DATA modeldata TYPE STANDARD TABLE OF ty_row WITH DEFAULT KEY.

  PROTECTED SECTION.
    DATA client TYPE REF TO /z2ui5/if_client.

    METHODS view_display.
    METHODS model_init.

  PRIVATE SECTION.
ENDCLASS.


CLASS /z2ui5/cl_smpc_app_137 IMPLEMENTATION.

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

    view->ele( n = `View` ns = `mvc`
        )->a( n = `xmlns`     v = `sap.ui.table`
        )->a( n = `xmlns:mvc` v = `sap.ui.core.mvc`
        )->a( n = `xmlns:m`   v = `sap.m`
        )->a( n = `height`    v = `100%`

        )->ele( n = `Page` ns = `m`
            )->a( n = `showHeader`      v = `false`
            )->a( n = `enableScrolling` v = `false`
            )->a( n = `class`           v = `sapUiContentPadding`

            )->ele( n = `content` ns = `m`
                )->ele( `Table`
                    )->a( n = `id`                 v = `table1`
                    )->a( n = `ariaLabelledBy`     v = `title`
                    )->a( n = `selectionMode`      v = `MultiToggle`
                    )->a( n = `rows`               v = client->_bind( modeldata )
                    )->a( n = `enableColumnFreeze` v = `true`

                    )->ele( `extension`
                        )->ele( n = `OverflowToolbar` ns = `m`
                            )->a( n = `style` v = `Clear`
                            )->tag( n = `Title` ns = `m`
                                )->a( n = `id`   v = `title`
                                )->a( n = `text` v = `Contacts`

                        )->end(
                    )->end(

                    )->ele( `columns`
                        )->ele( `Column`
                            )->a( n = `width`          v = `11rem`
                            )->a( n = `sortProperty`   v = `SUPPLIER`
                            )->a( n = `filterProperty` v = `SUPPLIER`
                            )->tag( n = `Label` ns = `m`
                                )->a( n = `text`      v = `Supplier`
                                )->a( n = `textAlign` v = `Center`
                                )->a( n = `width`     v = `100%`
                            )->ele( `template`
                                )->tag( n = `Text` ns = `m`
                                    )->a( n = `text` v = `{SUPPLIER}`

                            )->end(
                        )->end(

                        )->ele( `Column`
                            )->a( n = `width`          v = `11rem`
                            )->a( n = `sortProperty`   v = `STREET`
                            )->a( n = `filterProperty` v = `STREET`
                            )->a( n = `headerSpan`     v = `3,2`
                            )->ele( `multiLabels`
                                )->tag( n = `Label` ns = `m`
                                    )->a( n = `text`      v = `Contact`
                                    )->a( n = `textAlign` v = `Center`
                                    )->a( n = `width`     v = `100%`
                                )->tag( n = `Label` ns = `m`
                                    )->a( n = `text`      v = `Address`
                                    )->a( n = `textAlign` v = `Center`
                                    )->a( n = `width`     v = `100%`
                                )->tag( n = `Label` ns = `m`
                                    )->a( n = `text`      v = `Street`
                                    )->a( n = `textAlign` v = `Center`
                                    )->a( n = `width`     v = `100%`

                            )->end(
                            )->ele( `template`
                                )->tag( n = `Text` ns = `m`
                                    )->a( n = `text`     v = `{STREET}`
                                    )->a( n = `wrapping` v = `false`

                            )->end(
                        )->end(

                        )->ele( `Column`
                            )->a( n = `width`        v = `11rem`
                            )->a( n = `sortProperty` v = `CITY`
                            )->a( n = `headerSpan`   v = `2`
                            )->ele( `multiLabels`
                                )->tag( n = `Label` ns = `m`
                                    )->a( n = `text` v = `Contact`
                                )->tag( n = `Label` ns = `m`
                                    )->a( n = `text` v = `Address`
                                )->tag( n = `Label` ns = `m`
                                    )->a( n = `text`      v = `City`
                                    )->a( n = `textAlign` v = `Center`
                                    )->a( n = `width`     v = `100%`

                            )->end(
                            )->ele( `template`
                                )->tag( n = `Input` ns = `m`
                                    )->a( n = `value` v = `{CITY}`

                            )->end(
                        )->end(

                        )->ele( `Column`
                            )->a( n = `width`        v = `11rem`
                            )->a( n = `sortProperty` v = `PHONE`
                            )->ele( `multiLabels`
                                )->tag( n = `Label` ns = `m`
                                    )->a( n = `text` v = `Contact`
                                )->tag( n = `Label` ns = `m`
                                    )->a( n = `text`      v = `Phone`
                                    )->a( n = `textAlign` v = `Center`
                                    )->a( n = `width`     v = `100%`

                            )->end(
                            )->ele( `template`
                                )->tag( n = `Input` ns = `m`
                                    )->a( n = `value` v = `{PHONE}`

                            )->end(
                        )->end(

                        )->ele( `Column`
                            )->a( n = `width`  v = `8rem`
                            )->a( n = `hAlign` v = `End`
                            )->ele( `multiLabels`
                                )->tag( n = `Label` ns = `m`
                                    )->a( n = `visible` v = `false`
                                )->tag( n = `Label` ns = `m`
                                    )->a( n = `visible` v = `false`
                                )->tag( n = `Label` ns = `m`
                                    )->a( n = `text` v = `Open Orders`

                            )->end(
                            )->ele( `template`
                                )->tag( n = `Text` ns = `m`
                                    )->a( n = `text` v = `{OPENORDERS}` ).

    client->view_display( view->stringify( ) ).

  ENDMETHOD.


  METHOD model_init.

    DATA temp1 LIKE modeldata.
    DATA temp2 LIKE LINE OF temp1.
    CLEAR temp1.
    temp2-supplier = `Titanium`.
    temp2-street = `401 23rd St`.
    temp2-city = `Port Angeles`.
    temp2-phone = `5682-121-828`.
    temp2-openorders = 10.
    INSERT temp2 INTO TABLE temp1.
    temp2-supplier = `Technocom`.
    temp2-street = `51 39th St`.
    temp2-city = `Smallfield`.
    temp2-phone = `2212-853-789`.
    temp2-openorders = 0.
    INSERT temp2 INTO TABLE temp1.
    temp2-supplier = `Red Point Stores`.
    temp2-street = `451 55th St`.
    temp2-city = `Meridian`.
    temp2-phone = `2234-245-898`.
    temp2-openorders = 5.
    INSERT temp2 INTO TABLE temp1.
    temp2-supplier = `Technocom`.
    temp2-street = `40 21st St`.
    temp2-city = `Bethesda`.
    temp2-phone = `5512-125-643`.
    temp2-openorders = 0.
    INSERT temp2 INTO TABLE temp1.
    temp2-supplier = `Very Best Screens`.
    temp2-street = `123 72nd St`.
    temp2-city = `McLean`.
    temp2-phone = `5412-543-765`.
    temp2-openorders = 6.
    INSERT temp2 INTO TABLE temp1.
    modeldata = temp1.

  ENDMETHOD.

ENDCLASS.
