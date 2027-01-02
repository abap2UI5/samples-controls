" @keywords multiinput multi input sap.m multiinputwrapping verticallayout label item
" @summary Suggestions wrap automatically when longer then the dropdown width
" @origin sap.m.sample.MultiInputWrapping - https://sdk.openui5.org/entity/sap.m.MultiInput/sample/sap.m.sample.MultiInputWrapping (evidence: live 2026-11-15 - part of a collective run)
CLASS /z2ui5/cl_smpc_app_387 DEFINITION PUBLIC.

  PUBLIC SECTION.
    INTERFACES /z2ui5/if_app.

  PROTECTED SECTION.
    DATA client TYPE REF TO /z2ui5/if_client.

    METHODS view_display.

  PRIVATE SECTION.
ENDCLASS.


CLASS /z2ui5/cl_smpc_app_387 IMPLEMENTATION.

  METHOD /z2ui5/if_app~main.

    me->client = client.
    IF client->check_on_navigated( ) IS NOT INITIAL.
      view_display( ).
    ENDIF.

  ENDMETHOD.


  METHOD view_display.

    DATA view TYPE REF TO /z2ui5/cl_ui5_view_builder.
    view = /z2ui5/cl_ui5_view_builder=>factory( ).

    view->ele( n = `View` ns = `mvc`
        )->a( n = `xmlns`      v = `sap.m`
        )->a( n = `xmlns:l`    v = `sap.ui.layout`
        )->a( n = `xmlns:core` v = `sap.ui.core`
        )->a( n = `xmlns:mvc`  v = `sap.ui.core.mvc`

        )->ele( n = `VerticalLayout` ns = `l`
            )->a( n = `class` v = `sapUiContentPadding`
            )->a( n = `width` v = `100%`

            )->tag( `Label`
                )->a( n = `text`     v = `Product`
                )->a( n = `labelFor` v = `wrappingMultiInput`

            )->ele( `MultiInput`
                )->a( n = `id`             v = `wrappingMultiInput`
                )->a( n = `placeholder`    v = `Enter product`
                )->a( n = `showSuggestion` v = `true`
                )->a( n = `width`          v = `50%`

                )->ele( `suggestionItems`
                    )->tag( n = `Item` ns = `core`
                        )->a( n = `key` v = `1`
                        )->a( n = `text`
                                 v = `Wireless DSL/ Repeater and Print Server Lorem ipsum dolar st amet, consetetur sadipscing elitr, sed diam nonumy eirmod tempor incidunt ut labore et ` &&
                                     `dolore magna aliquyam erat, diam nonumy eirmod tempor individunt ut labore et dolore magna aliquyam erat, sed justo et ea rebum.`
                    )->tag( n = `Item` ns = `core`
                        )->a( n = `key` v = `2`
                        )->a( n = `text`
                                 v = `7" Widescreen Portable DVD Player w MP3, consetetur sadipscing, sed diam nonumy eirmod tempor invidunt ut labore et dolore et dolore magna aliquyam ` &&
                                     `erat, sed diam voluptua. At vero eos et accusam et justo duo dolores et ea rebum. Stet clita kasd gubergen, no sea takimata. Tortor pretium viverra ` &&
                                     `suspendisse potenti nullam.`
                    )->tag( n = `Item` ns = `core`
                        )->a( n = `key`  v = `3`
                        )->a( n = `text` v = `Portable DVD Player with 9" LCD Monitor` ).

    client->view_display( view->stringify( ) ).

  ENDMETHOD.

ENDCLASS.
