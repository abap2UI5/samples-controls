" @keywords objectattribute object attribute sap.m objectattributeintable table column text columnlistitem objectidentifier
" @summary This is an example of Object Attribute used inside Table.
" @origin sap.m.sample.ObjectAttributeInTable - https://sdk.openui5.org/entity/sap.m.ObjectAttribute/sample/sap.m.sample.ObjectAttributeInTable (evidence: live 2026-11-15 - part of a collective run)
CLASS /z2ui5/cl_smpc_app_191 DEFINITION PUBLIC.

  PUBLIC SECTION.
    INTERFACES /z2ui5/if_app.

    TYPES:
      BEGIN OF ty_s_product,
        product  TYPE string,
        supplier TYPE string,
      END OF ty_s_product.
    DATA t_products TYPE STANDARD TABLE OF ty_s_product WITH EMPTY KEY.

  PROTECTED SECTION.
    DATA client TYPE REF TO /z2ui5/if_client.

    METHODS view_display.
    METHODS model_init.

  PRIVATE SECTION.
ENDCLASS.


CLASS /z2ui5/cl_smpc_app_191 IMPLEMENTATION.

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
        )->a( n = `xmlns`     v = `sap.m`
        )->a( n = `xmlns:mvc` v = `sap.ui.core.mvc`

        )->ele( `Table`
            )->a( n = `id`    v = `idProductsTable`
            )->a( n = `items` v = client->_bind( t_products )

            )->ele( `columns`
                )->ele( `Column`
                    )->tag( `Text`
                        )->a( n = `text` v = `Products`

                )->end(
                )->ele( `Column`
                    )->tag( `Text`
                        )->a( n = `text` v = `Supplier`

                )->end(
                )->ele( `Column`
                    )->tag( `Text`
                        )->a( n = `text` v = `Supplier (active)`

                )->end(
            )->end(
            )->ele( `ColumnListItem`
                )->tag( `ObjectIdentifier`
                    )->a( n = `text` v = `{PRODUCT}`
                )->tag( `ObjectAttribute`
                    )->a( n = `text` v = `{SUPPLIER}`
                )->tag( `ObjectAttribute`
                    )->a( n = `text`   v = `{SUPPLIER}`
                    )->a( n = `active` v = `true` ).

    client->view_display( view->stringify( ) ).

  ENDMETHOD.


  METHOD model_init.

    " the original controller's inline /modelData rows, moved verbatim onto the
    " one default model (pure root rename, see sidecar NOTE)
    t_products = VALUE #(
      ( product = `Power Projector 4713` supplier = `Robert Brown Entertainment` )
      ( product = `HT-1022`              supplier = `Pear Computing Services` )
      ( product = `Ergo Screen E-III`    supplier = `DelBont Industries` )
      ( product = `Gladiator MX`         supplier = `Asia High tech` )
      ( product = `Hurricane GX`         supplier = `Telecomunicaciones Star` )
      ( product = `Notebook Basic 17`    supplier = `Pear Computing Services` )
      ( product = `ITelO Vault SAT`      supplier = `New Line Design` )
      ( product = `Hurricane GX`         supplier = `Robert Brown Entertainment` )
      ( product = `Webcam`               supplier = `Getränkegroßhandel Janssen` )
      ( product = `Deskjet Super Highspeed` supplier = `Vente Et Réparation de Ordinateur` ) ).

  ENDMETHOD.

ENDCLASS.
