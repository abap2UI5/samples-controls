" @keywords select sap.m selectvaluestate hbox label item
" @summary Visualizes the validation state of the control, for example, Error, Warning and Success.
" @origin sap.m.sample.SelectValueState - https://sdk.openui5.org/entity/sap.m.Select/sample/sap.m.sample.SelectValueState (evidence: live 2026-11-15 - part of a collective run)
CLASS /z2ui5/cl_smpc_app_373 DEFINITION PUBLIC.

  PUBLIC SECTION.
    INTERFACES /z2ui5/if_app.

    TYPES:
      BEGIN OF ty_s_product,
        productid TYPE string,
        name      TYPE string,
      END OF ty_s_product.
    DATA t_products TYPE STANDARD TABLE OF ty_s_product WITH EMPTY KEY.

    DATA selected_error       TYPE string.
    DATA selected_warning     TYPE string.
    DATA selected_success     TYPE string.
    DATA selected_information TYPE string.

  PROTECTED SECTION.
    DATA client TYPE REF TO /z2ui5/if_client.

    METHODS view_display.
    METHODS model_init.

  PRIVATE SECTION.
ENDCLASS.


CLASS /z2ui5/cl_smpc_app_373 IMPLEMENTATION.

  METHOD /z2ui5/if_app~main.

    me->client = client.
    IF client->check_on_init( ).
      model_init( ).
      view_display( ).
    ELSEIF client->check_on_navigated( ).
      view_display( ).
    ENDIF.

  ENDMETHOD.


  METHOD view_display.

    DATA(view) = /z2ui5/cl_ui5_view_builder=>factory( ).

    view->ele( n = `View` ns = `mvc`
        )->a( n = `height`     v = `100%`
        )->a( n = `xmlns:core` v = `sap.ui.core`
        )->a( n = `xmlns:mvc`  v = `sap.ui.core.mvc`
        )->a( n = `xmlns`      v = `sap.m`

        )->ele( `Page`
            )->a( n = `showHeader` v = `false`

            )->ele( `content`
                )->ele( `HBox`
                    )->a( n = `class` v = `sapUiMediumMarginBottom`

                    )->tag( `Label`
                        )->a( n = `text`     v = `Error state`
                        )->a( n = `labelFor` v = `errorSelect`
                        )->a( n = `class`    v = `sapUiTinyMarginEnd sapUiTinyMarginTop`

                    )->ele( `Select`
                        )->a( n = `id`             v = `errorSelect`
                        )->a( n = `forceSelection` v = `true`
                        )->a( n = `selectedKey`    v = client->_bind( selected_error )
                        )->a( n = `valueState`     v = `Error`
                        )->a( n = `valueStateText` v = `error value state text`
                        " the four Selects share one product table (see the sidecar NOTE)
                        )->a( n = `items`          v = |\{ path: '{ client->_bind_path( t_products ) }', sorter: \{ path: 'NAME' \} \}|

                        )->tag( n = `Item` ns = `core`
                            )->a( n = `key`  v = `{PRODUCTID}`
                            )->a( n = `text` v = `{NAME}`

                    )->end(
                )->end(

                )->ele( `HBox`
                    )->a( n = `class` v = `sapUiMediumMarginBottom`

                    )->tag( `Label`
                        )->a( n = `text`     v = `Warning state`
                        )->a( n = `labelFor` v = `warningSelect`
                        )->a( n = `class`    v = `sapUiTinyMarginEnd sapUiTinyMarginTop`

                    )->ele( `Select`
                        )->a( n = `id`             v = `warningSelect`
                        )->a( n = `forceSelection` v = `true`
                        )->a( n = `selectedKey`    v = client->_bind( selected_warning )
                        )->a( n = `valueState`     v = `Warning`
                        )->a( n = `valueStateText` v = `This is a Level 1 explanation. The items Lorem and Ipsum are not recommended from the system.`
                        )->a( n = `items`          v = |\{ path: '{ client->_bind_path( t_products ) }', sorter: \{ path: 'NAME' \} \}|

                        )->tag( n = `Item` ns = `core`
                            )->a( n = `key`  v = `{PRODUCTID}`
                            )->a( n = `text` v = `{NAME}`

                    )->end(
                )->end(

                )->ele( `HBox`
                    )->a( n = `class` v = `sapUiMediumMarginBottom`

                    )->tag( `Label`
                        )->a( n = `text`     v = `Success state`
                        )->a( n = `labelFor` v = `successSelect`
                        )->a( n = `class`    v = `sapUiTinyMarginEnd sapUiTinyMarginTop`

                    )->ele( `Select`
                        )->a( n = `id`             v = `successSelect`
                        )->a( n = `forceSelection` v = `true`
                        )->a( n = `selectedKey`    v = client->_bind( selected_success )
                        )->a( n = `valueState`     v = `Success`
                        )->a( n = `valueStateText` v = `success value state text`
                        )->a( n = `items`          v = |\{ path: '{ client->_bind_path( t_products ) }', sorter: \{ path: 'NAME' \} \}|

                        )->tag( n = `Item` ns = `core`
                            )->a( n = `key`  v = `{PRODUCTID}`
                            )->a( n = `text` v = `{NAME}`

                    )->end(
                )->end(

                )->ele( `HBox`
                    )->a( n = `class` v = `sapUiMediumMarginBottom`

                    )->tag( `Label`
                        )->a( n = `text`     v = `Information state`
                        )->a( n = `labelFor` v = `informationSelect`
                        )->a( n = `class`    v = `sapUiTinyMarginEnd sapUiTinyMarginTop`

                    )->ele( `Select`
                        )->a( n = `id`             v = `informationSelect`
                        )->a( n = `forceSelection` v = `true`
                        )->a( n = `selectedKey`    v = client->_bind( selected_information )
                        )->a( n = `valueState`     v = `Information`
                        )->a( n = `valueStateText` v = `information value state text`
                        )->a( n = `items`          v = |\{ path: '{ client->_bind_path( t_products ) }', sorter: \{ path: 'NAME' \} \}|

                        )->tag( n = `Item` ns = `core`
                            )->a( n = `key`  v = `{PRODUCTID}`
                            )->a( n = `text` v = `{NAME}` ).

    client->view_display( view->stringify( ) ).

  ENDMETHOD.


  METHOD model_init.

    " Data of the inline JSON model defined in the original sample controller.
    " The original assigns the very same aProducts array to all four collection
    " keys and gives each Select its own selectedKey.
    selected_error       = `HT-998`.
    selected_warning     = `HT-999`.
    selected_success     = `HT-1000`.
    selected_information = `HT-1007`.

    t_products = VALUE #(
      ( productid = `HT-998`  name = `Notebook Basic 11` )
      ( productid = `HT-999`  name = `Notebook Basic 13` )
      ( productid = `HT-1000` name = `Notebook Basic 15` )
      ( productid = `HT-1001` name = `Notebook Basic 17` )
      ( productid = `HT-1002` name = `Notebook Basic 18` )
      ( productid = `HT-1003` name = `Notebook Basic 19` )
      ( productid = `HT-1007` name = `ITelO Vault` )
      ( productid = `HT-1008` name = `Notebook Professional 11` )
      ( productid = `HT-1009` name = `Notebook Professional 13` )
      ( productid = `HT-1010` name = `Notebook Professional 15` )
      ( productid = `HT-1011` name = `Notebook Professional 17` )
      ( productid = `HT-1012` name = `Notebook Professional 19` )
      ( productid = `HT-1020` name = `ITelO Vault Net` )
      ( productid = `HT-1021` name = `ITelO Vault SAT` )
      ( productid = `HT-1022` name = `Comfort Easy` )
      ( productid = `HT-1023` name = `Comfort Senior` ) ).

  ENDMETHOD.

ENDCLASS.
